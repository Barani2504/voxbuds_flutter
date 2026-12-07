from __future__ import annotations

import os
import re
import time
from pathlib import Path
from typing import Generator

import allure
import pytest
import requests
from appium import webdriver
from appium.options.android import UiAutomator2Options

REPORTS_DIR = Path(__file__).resolve().parent / "reports"
SCREENSHOTS_DIR = REPORTS_DIR / "screenshots"
SCREENSHOTS_DIR.mkdir(parents=True, exist_ok=True)


def _safe_filename(name: str) -> str:
    return re.sub(r"[^A-Za-z0-9_.-]+", "_", name).strip("_")


@pytest.fixture(scope="session")
def qa_config() -> dict[str, str]:
    return {
        "appium_url": os.environ.get("APPIUM_SERVER_URL", "http://127.0.0.1:4723"),
        "device_name": os.environ.get("ANDROID_DEVICE_NAME", "emulator-5554"),
        "app_package": os.environ.get("APP_PACKAGE", "com.voxbuds.app.dev"),
        "app_activity": os.environ.get("APP_ACTIVITY", "com.voxbuds.app.MainActivity"),
        "app_path": os.environ.get("APP_PATH", ""),
        "backend_url": os.environ.get("VOX_QA_BACKEND_URL", "http://127.0.0.1:54321"),
    }


@pytest.fixture(scope="session")
def qa_user() -> dict[str, str]:
    suffix = str(int(time.time()))[-6:]
    return {
        "display_name": f"QA Tester {suffix}",
        "username": f"qa_tester_{suffix}",
        "email": f"qa.{suffix}@voxbuds.test",
        "password": "VoxBudsQA2026!",
        "weak_password": "weak",
    }


@pytest.fixture(scope="session")
def backend_client(qa_config: dict[str, str]) -> requests.Session:
    session = requests.Session()
    session.headers.update({"Accept": "application/json"})
    # Verify local CI backend is reachable if configured
    url = f"{qa_config['backend_url'].rstrip('/')}/_qa/state"
    try:
        session.get(url, timeout=3)
    except requests.RequestException:
        pass
    return session


@pytest.fixture(scope="session")
def driver(qa_config: dict[str, str]) -> Generator[webdriver.Remote, None, None]:
    options = UiAutomator2Options()
    options.platform_name = "Android"
    options.automation_name = "UiAutomator2"
    options.device_name = qa_config["device_name"]
    options.app_package = qa_config["app_package"]
    options.app_activity = qa_config["app_activity"]
    if qa_config["app_path"]:
        options.app = qa_config["app_path"]
    options.no_reset = False
    options.full_reset = False
    options.new_command_timeout = 180
    options.auto_grant_permissions = True
    options.disable_window_animation = True
    options.set_capability("appium:ignoreHiddenApiPolicyError", True)
    options.set_capability("appium:enableMultiWindows", True)
    options.set_capability("appium:adbExecTimeout", 60000)
    options.set_capability("appium:uiautomator2ServerInstallTimeout", 60000)
    options.set_capability("appium:uiautomator2ServerLaunchTimeout", 60000)
    options.set_capability("appium:autoLaunch", True)

    drv = webdriver.Remote(qa_config["appium_url"], options=options)
    # Never mix non-zero implicit wait with explicit WebDriverWait in Appium
    drv.implicitly_wait(0)
    try:
        drv.save_screenshot(str(SCREENSHOTS_DIR / "00_app_launched.png"))
    except Exception:
        pass
    yield drv
    try:
        drv.quit()
    except Exception:
        pass


@pytest.hookimpl(hookwrapper=True, tryfirst=True)
def pytest_runtest_makereport(item: pytest.Item, call: pytest.CallInfo[None]):
    outcome = yield
    rep = outcome.get_result()
    if rep.when == "call" and rep.failed:
        drv = item.funcargs.get("driver")
        if drv is not None:
            fname = _safe_filename(f"FAIL_{item.name}_{int(time.time())}.png")
            shot_path = SCREENSHOTS_DIR / fname
            try:
                drv.save_screenshot(str(shot_path))
                allure.attach.file(
                    str(shot_path),
                    name=f"Failure Screenshot - {item.name}",
                    attachment_type=allure.attachment_type.PNG,
                )
                xml_path = SCREENSHOTS_DIR / f"{_safe_filename(item.name)}_source.xml"
                xml_path.write_text(drv.page_source, encoding="utf-8")
                allure.attach(
                    drv.page_source,
                    name=f"Page Source - {item.name}",
                    attachment_type=allure.attachment_type.XML,
                )
            except Exception:
                pass
