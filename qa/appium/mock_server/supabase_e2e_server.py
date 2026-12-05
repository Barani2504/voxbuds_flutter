#!/usr/bin/env python3
"""Lightweight stateful Supabase GoTrue + PostgREST E2E server for Appium CI.

Runs outside Flutter `lib/` on 127.0.0.1:54321 (forwarded into the Android
Emulator via `adb reverse tcp:54321 tcp:54321`) so the unmodified APK executes
real HTTP requests for Sign Up, Password Verification Login, Profiles, Chats,
Friendships, Playlists, Live Sessions, Daily Drops, and Track Echoes.
"""

from __future__ import annotations

import base64
import json
import os
import threading
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse


def _b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def _make_jwt(user_id: str, email: str) -> str:
    header = _b64url(json.dumps({"alg": "HS256", "typ": "JWT"}).encode("utf-8"))
    payload = _b64url(
        json.dumps(
            {
                "sub": user_id,
                "email": email,
                "aud": "authenticated",
                "role": "authenticated",
                "iat": int(time.time()),
                "exp": int(time.time()) + 7200,
            }
        ).encode("utf-8")
    )
    sig = _b64url(b"voxbuds-ci-e2e-signature")
    return f"{header}.{payload}.{sig}"


class _StateStore:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.auth_users: dict[str, dict] = {}  # email -> user + password
        self.tokens: dict[str, dict] = {}  # access_token -> user
        self.tables: dict[str, list[dict]] = {
            "vox_app_config": [],
            "vox_profiles": [
                {
                    "id": "qa_peer_elena",
                    "auth_uid": None,
                    "email": "elena@qa.voxbuds.app",
                    "display_name": "Elena Brooks",
                    "username": "elenabrooks",
                    "bio": "QA peer listener for multi-user chat E2E verification.",
                    "crew_id": "orchid",
                    "invite_code": "VX8M3K2P",
                    "updated_at": "2026-01-01T00:00:00Z",
                }
            ],
            "vox_tracks": [
                {
                    "id": "e2e_track_1",
                    "title": "Tum Hi Ho",
                    "artist_id": "e2e_art_1",
                    "artist_name": "Arijit Singh",
                    "artist_genre": "Bollywood",
                    "album_id": "e2e_alb_1",
                    "album_title": "Aashiqui 2",
                    "duration_seconds": 262,
                    "plays": 42000000,
                    "bpm": 94,
                    "youtube_video_id": "Umqb9KENgmk",
                    "stream_url": "",
                    "thumbnail_url": "https://i.ytimg.com/vi/Umqb9KENgmk/hqdefault.jpg",
                    "license": "VibeTube Live",
                    "updated_at": "2026-01-01T00:00:00Z",
                },
                {
                    "id": "e2e_track_2",
                    "title": "Kesariya",
                    "artist_id": "e2e_art_1",
                    "artist_name": "Arijit Singh",
                    "artist_genre": "Bollywood",
                    "album_id": "e2e_alb_2",
                    "album_title": "Brahmastra",
                    "duration_seconds": 268,
                    "plays": 51000000,
                    "bpm": 98,
                    "youtube_video_id": "BddP6PYo2gs",
                    "stream_url": "",
                    "thumbnail_url": "https://i.ytimg.com/vi/BddP6PYo2gs/hqdefault.jpg",
                    "license": "VibeTube Live",
                    "updated_at": "2026-01-01T00:00:00Z",
                },
            ],
            "vox_user_state": [],
            "vox_playlists": [],
            "vox_chat_threads": [],
            "vox_chat_messages": [],
            "vox_friendships": [],
            "vox_live_sessions": [],
            "vox_daily_drops": [],
            "vox_track_echoes": [],
            "vox_reports": [],
        }

    def snapshot(self) -> dict:
        with self.lock:
            return {
                "auth_emails": list(self.auth_users.keys()),
                "counts": {k: len(v) for k, v in self.tables.items()},
                "tables": self.tables,
            }


STORE = _StateStore()


class SupabaseE2EHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt: str, *args: object) -> None:  # noqa: A003
        # Concise structured stdout logs for CI artifact inspection
        print(f"[SupabaseE2E] {self.address_string()} - {fmt % args}", flush=True)

    def _send_json(
        self,
        status: int,
        payload: object,
        extra_headers: dict[str, str] | None = None,
    ) -> None:
        body = json.dumps(payload).encode("utf-8") if payload is not None else b""
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        if extra_headers:
            for k, v in extra_headers.items():
                self.send_header(k, v)
        self.end_headers()
        if body:
            self.wfile.write(body)

    def _read_json_body(self) -> object:
        length = int(self.headers.get("Content-Length", "0") or "0")
        if length <= 0:
            return {}
        raw = self.rfile.read(length).decode("utf-8", errors="replace")
        try:
            return json.loads(raw)
        except json.JSONDecodeError:
            return {}

    def do_OPTIONS(self) -> None:  # noqa: N802
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET,POST,PATCH,DELETE,OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "*")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        path = parsed.path

        if path in ("/health", "/"):
            self._send_json(200, {"status": "ok"})
            return

        if path == "/_qa/state":
            self._send_json(200, STORE.snapshot())
            return

        if path == "/auth/v1/user":
            auth_header = self.headers.get("Authorization", "")
            token = auth_header.removeprefix("Bearer ").strip()
            with STORE.lock:
                user = STORE.tokens.get(token)
            if not user:
                self._send_json(401, {"error": "invalid_token", "message": "Invalid JWT"})
                return
            self._send_json(200, user["user_obj"])
            return

        if path.startswith("/rest/v1/"):
            table = path.removeprefix("/rest/v1/").strip("/")
            qs = parse_qs(parsed.query)
            with STORE.lock:
                rows = list(STORE.tables.get(table, []))

            # Filter `col=eq.val`
            for col, vals in qs.items():
                if col in ("select", "order", "limit", "offset"):
                    continue
                for v in vals:
                    if v.startswith("eq."):
                        target = v.removeprefix("eq.")
                        rows = [r for r in rows if str(r.get(col, "")) == target]

            if "order" in qs and qs["order"]:
                order_expr = qs["order"][0]
                col_name = order_expr.split(".")[0]
                desc = ".desc" in order_expr
                rows.sort(key=lambda r: str(r.get(col_name, "")), reverse=desc)

            if "limit" in qs and qs["limit"]:
                try:
                    rows = rows[: int(qs["limit"][0])]
                except ValueError:
                    pass

            accept = self.headers.get("Accept", "")
            if "application/vnd.pgrst.object+json" in accept:
                if not rows:
                    self._send_json(
                        406,
                        {
                            "code": "PGRST116",
                            "message": "JSON object requested, multiple (or no) rows returned",
                        },
                    )
                    return
                self._send_json(200, rows[0])
                return

            self._send_json(200, rows)
            return

        self._send_json(404, {"error": "not_found", "path": path})

    def do_POST(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        path = parsed.path
        body = self._read_json_body()

        if path == "/auth/v1/signup":
            email = str((body or {}).get("email", "")).strip().lower()
            password = str((body or {}).get("password", ""))
            user_meta = (body or {}).get("data") or {}
            if not email or not password:
                self._send_json(400, {"message": "Email and password are required."})
                return
            with STORE.lock:
                if email in STORE.auth_users:
                    self._send_json(422, {"message": "User already registered."})
                    return
                uid = str(uuid.uuid4())
                now_iso = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
                user_obj = {
                    "id": uid,
                    "aud": "authenticated",
                    "role": "authenticated",
                    "email": email,
                    "email_confirmed_at": now_iso,
                    "confirmed_at": now_iso,
                    "app_metadata": {"provider": "email", "providers": ["email"]},
                    "user_metadata": user_meta,
                    "created_at": now_iso,
                    "updated_at": now_iso,
                }
                token = _make_jwt(uid, email)
                session_payload = {
                    "access_token": token,
                    "token_type": "bearer",
                    "expires_in": 7200,
                    "expires_at": int(time.time()) + 7200,
                    "refresh_token": f"refresh_{uid}",
                    "user": user_obj,
                }
                entry = {"password": password, "user_obj": user_obj}
                STORE.auth_users[email] = entry
                STORE.tokens[token] = entry
            self._send_json(200, session_payload)
            return

        if path == "/auth/v1/token":
            qs = parse_qs(parsed.query)
            grant = qs.get("grant_type", ["password"])[0]
            if grant == "refresh_token":
                refresh_tok = str((body or {}).get("refresh_token", ""))
                uid = refresh_tok.removeprefix("refresh_")
                with STORE.lock:
                    matched = next(
                        (u for u in STORE.auth_users.values() if u["user_obj"]["id"] == uid),
                        None,
                    )
                    if not matched:
                        self._send_json(400, {"message": "Invalid refresh token."})
                        return
                    user_obj = matched["user_obj"]
                    token = _make_jwt(user_obj["id"], user_obj["email"])
                    STORE.tokens[token] = matched
                self._send_json(
                    200,
                    {
                        "access_token": token,
                        "token_type": "bearer",
                        "expires_in": 7200,
                        "expires_at": int(time.time()) + 7200,
                        "refresh_token": refresh_tok,
                        "user": user_obj,
                    },
                )
                return

            email = str((body or {}).get("email", "")).strip().lower()
            password = str((body or {}).get("password", ""))
            with STORE.lock:
                entry = STORE.auth_users.get(email)
                if not entry or entry["password"] != password:
                    self._send_json(
                        400,
                        {"error": "invalid_grant", "message": "Invalid login credentials"},
                    )
                    return
                user_obj = entry["user_obj"]
                token = _make_jwt(user_obj["id"], email)
                STORE.tokens[token] = entry
            self._send_json(
                200,
                {
                    "access_token": token,
                    "token_type": "bearer",
                    "expires_in": 7200,
                    "expires_at": int(time.time()) + 7200,
                    "refresh_token": f"refresh_{user_obj['id']}",
                    "user": user_obj,
                },
            )
            return

        if path == "/auth/v1/logout":
            self._send_json(204, None)
            return

        if path.startswith("/rest/v1/"):
            table = path.removeprefix("/rest/v1/").strip("/")
            incoming = body if isinstance(body, list) else [body]
            inserted = []
            with STORE.lock:
                tbl = STORE.tables.setdefault(table, [])
                for row in incoming:
                    if not isinstance(row, dict):
                        continue
                    pk_key = (
                        "user_id"
                        if table == "vox_user_state"
                        else ("key" if table == "vox_app_config" else "id")
                    )
                    pk_val = row.get(pk_key)
                    existing_idx = next(
                        (i for i, r in enumerate(tbl) if r.get(pk_key) == pk_val and pk_val is not None),
                        -1,
                    )
                    if existing_idx >= 0:
                        merged = {**tbl[existing_idx], **row}
                        tbl[existing_idx] = merged
                        inserted.append(merged)
                    else:
                        tbl.append(row)
                        inserted.append(row)
            self._send_json(201, inserted)
            return

        self._send_json(404, {"error": "not_found", "path": path})

    def do_PATCH(self) -> None:  # noqa: N802
        self.do_POST()

    def do_DELETE(self) -> None:  # noqa: N802
        parsed = urlparse(self.path)
        path = parsed.path
        if path.startswith("/rest/v1/"):
            table = path.removeprefix("/rest/v1/").strip("/")
            qs = parse_qs(parsed.query)
            with STORE.lock:
                rows = STORE.tables.get(table, [])
                kept = []
                for r in rows:
                    match = True
                    for col, vals in qs.items():
                        for v in vals:
                            if v.startswith("eq.") and str(r.get(col, "")) != v.removeprefix("eq."):
                                match = False
                    if not match:
                        kept.append(r)
                STORE.tables[table] = kept
            self._send_json(200, [])
            return
        self._send_json(404, {"error": "not_found"})


def main() -> None:
    port = int(os.environ.get("VOX_E2E_PORT", "54321"))
    server = ThreadingHTTPServer(("127.0.0.1", port), SupabaseE2EHandler)
    print(f"VoxBuds CI Supabase E2E server listening on http://127.0.0.1:{port}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
