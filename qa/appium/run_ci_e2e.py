"""CI and local orchestrator for VoxBuds Appium 2 E2E tests.

Launches the stateful Supabase E2E backend and Appium 2 server cleanly with
isolated file descriptors (preventing @actions/exec pipe hangs in CI), verifies
adb reverse forwarding, executes pytest with HTML/JUnit/Allure reporting,
and guarantees clean teardown of spawned server process groups.
"""

from __future__ import annotations

import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import time
import urllib.error
import urllib.request

QA_DIR = Path(__file__).resolve().parent
VOXBUDS_DIR = QA_DIR.parent.parent
REPORTS_DIR = QA_DIR / "reports"


def _tail_file(path: Path, lines: int = 80) -> str:
  if not path.exists():
    return f"<missing log: {path}>"
  content = path.read_text(encoding="utf-8", errors="replace").splitlines()
  return "\n".join(content[-lines:])


def _wait_http(url: str, timeout_s: float, proc: subprocess.Popen[bytes] | None = None) -> bool:
  deadline = time.monotonic() + timeout_s
  while time.monotonic() < deadline:
    if proc is not None and proc.poll() is not None:
      return False
    try:
      with urllib.request.urlopen(url, timeout=2.0) as resp:
        if 200 <= resp.status < 500:
          return True
    except (urllib.error.URLError, TimeoutError, OSError):
      pass
    time.sleep(1.0)
  return False


def _stop_proc(proc: subprocess.Popen[bytes] | None, name: str) -> None:
  if proc is None or proc.poll() is not None:
    return
  print(f"[run_ci_e2e] Stopping {name} (pid={proc.pid})...", flush=True)
  try:
    if os.name == "posix" and hasattr(os, "killpg"):
      os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    else:
      proc.terminate()
    proc.wait(timeout=5)
  except Exception:
    try:
      if os.name == "posix" and hasattr(os, "killpg"):
        os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
      else:
        proc.kill()
      proc.wait(timeout=5)
    except Exception as exc:
      print(f"[run_ci_e2e] Warning killing {name}: {exc}", flush=True)


def _resolve_appium_bin() -> str:
  explicit = os.environ.get("APPIUM_BIN")
  if explicit and Path(explicit).exists():
    return explicit
  local_bin = VOXBUDS_DIR / ".appium_cli" / "node_modules" / ".bin" / "appium"
  if local_bin.exists():
    return str(local_bin)
  found = shutil.which("appium")
  if found:
    return found
  raise FileNotFoundError("Could not locate 'appium' binary in APPIUM_BIN, .appium_cli, or PATH")


def _ensure_adb_ready(mock_port: int) -> None:
  print("[run_ci_e2e] Waiting for Android device/emulator via adb...", flush=True)
  subprocess.run(["adb", "wait-for-device"], check=True, timeout=90)

  deadline = time.monotonic() + 90
  while time.monotonic() < deadline:
    res = subprocess.run(
        ["adb", "shell", "getprop", "sys.boot_completed"],
        capture_output=True,
        text=True,
        timeout=15,
    )
    if res.stdout.strip() == "1":
      break
    time.sleep(2)
  else:
    raise TimeoutError("Emulator sys.boot_completed did not become 1 within 90s")

  subprocess.run(
      ["adb", "reverse", f"tcp:{mock_port}", f"tcp:{mock_port}"],
      check=True,
      timeout=15,
  )
  rev = subprocess.run(["adb", "reverse", "--list"], capture_output=True, text=True, timeout=10)
  print(f"[run_ci_e2e] adb reverse active: {rev.stdout.strip()}", flush=True)

  apk_path = os.environ.get("APP_PATH") or os.environ.get("E2E_APK_PATH")
  if apk_path and Path(apk_path).is_file():
    print(f"[run_ci_e2e] Pre-installing APK onto emulator: {apk_path}", flush=True)
    install_res = subprocess.run(
        ["adb", "install", "-r", "-g", apk_path],
        capture_output=True,
        text=True,
        timeout=180,
    )
    print(
        f"[run_ci_e2e] adb install rc={install_res.returncode}: "
        f"{install_res.stdout.strip()} {install_res.stderr.strip()}",
        flush=True,
    )
    if install_res.returncode != 0:
      raise RuntimeError(f"adb install failed: {install_res.stderr.strip()}")


def main() -> int:
  t0 = time.monotonic()
  REPORTS_DIR.mkdir(parents=True, exist_ok=True)
  (REPORTS_DIR / "screenshots").mkdir(parents=True, exist_ok=True)
  (REPORTS_DIR / "allure-results").mkdir(parents=True, exist_ok=True)
  mock_log_path = REPORTS_DIR / "supabase-e2e-server.log"
  appium_log_path = REPORTS_DIR / "appium-server.log"

  mock_port = int(os.environ.get("E2E_MOCK_PORT", "54321"))
  appium_port = int(os.environ.get("APPIUM_PORT", "4723"))
  pytest_timeout_s = int(os.environ.get("E2E_PYTEST_WALL_TIMEOUT", "720"))

  mock_proc: subprocess.Popen[bytes] | None = None
  appium_proc: subprocess.Popen[bytes] | None = None
  mock_log = mock_log_path.open("wb")
  appium_log = appium_log_path.open("wb")
  exit_code = 1

  try:
    mock_env = os.environ.copy()
    mock_env["E2E_MOCK_PORT"] = str(mock_port)
    mock_env["PYTHONUNBUFFERED"] = "1"
    mock_script = QA_DIR / "mock_server" / "supabase_e2e_server.py"
    print(f"[run_ci_e2e +0s] Starting E2E Supabase backend on 127.0.0.1:{mock_port}...", flush=True)
    mock_proc = subprocess.Popen(
        [sys.executable, "-u", str(mock_script)],
        cwd=str(QA_DIR),
        env=mock_env,
        stdin=subprocess.DEVNULL,
        stdout=mock_log,
        stderr=subprocess.STDOUT,
        close_fds=True,
        start_new_session=True,
    )
    if not _wait_http(f"http://127.0.0.1:{mock_port}/_qa/state", 20.0, mock_proc):
      print("[run_ci_e2e] ERROR: E2E Supabase backend failed to become ready!", flush=True)
      print(_tail_file(mock_log_path), flush=True)
      return 1
    print(f"[run_ci_e2e +{int(time.monotonic()-t0)}s] E2E Supabase backend healthy.", flush=True)

    _ensure_adb_ready(mock_port)

    appium_bin = _resolve_appium_bin()
    appium_env = os.environ.copy()
    appium_env.setdefault("APPIUM_HOME", str(VOXBUDS_DIR / ".appium_home"))
    print(f"[run_ci_e2e +{int(time.monotonic()-t0)}s] Starting Appium server ({appium_bin}) on port {appium_port}...", flush=True)
    appium_proc = subprocess.Popen(
        [
            appium_bin,
            "--relaxed-security",
            "--address",
            "127.0.0.1",
            "--port",
            str(appium_port),
            "--log-timestamp",
        ],
        cwd=str(VOXBUDS_DIR),
        env=appium_env,
        stdin=subprocess.DEVNULL,
        stdout=appium_log,
        stderr=subprocess.STDOUT,
        close_fds=True,
        start_new_session=True,
    )
    if not _wait_http(f"http://127.0.0.1:{appium_port}/status", 45.0, appium_proc):
      print("[run_ci_e2e] ERROR: Appium server failed to become ready!", flush=True)
      print(_tail_file(appium_log_path), flush=True)
      return 1
    print("[run_ci_e2e] Appium server healthy.", flush=True)

    pytest_cmd = [
        sys.executable,
        "-m",
        "pytest",
        "-v",
        "--tb=short",
        "--timeout=120",
        "--html=reports/appium-report.html",
        "--self-contained-html",
        "--junitxml=reports/junit-results.xml",
        "--alluredir=reports/allure-results",
    ]
    print(f"[run_ci_e2e] Executing: {' '.join(pytest_cmd)}", flush=True)
    try:
      result = subprocess.run(pytest_cmd, cwd=str(QA_DIR), timeout=pytest_timeout_s)
      exit_code = result.returncode
    except subprocess.TimeoutExpired:
      print(f"[run_ci_e2e] ERROR: pytest exceeded {pytest_timeout_s}s wall timeout.", flush=True)
      exit_code = 124
    return exit_code
  finally:
    _stop_proc(appium_proc, "Appium server")
    _stop_proc(mock_proc, "E2E Supabase backend")
    mock_log.close()
    appium_log.close()
    if exit_code != 0:
      print("\n=== Last 80 lines of mock_supabase.log ===", flush=True)
      print(_tail_file(mock_log_path, 80), flush=True)
      print("\n=== Last 80 lines of appium_server.log ===", flush=True)
      print(_tail_file(appium_log_path, 80), flush=True)


if __name__ == "__main__":
  raise SystemExit(main())
