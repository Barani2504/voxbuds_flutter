from __future__ import annotations

import time
import allure
import pytest
import requests

from pages.app_pages import SessionsPage, ShellNavPage


@allure.epic("VoxBuds E2E")
@allure.feature("Live Listening Sessions & VoxRoom")
@pytest.mark.sessions
def test_09_create_and_interact_live_session_room(
    driver,
    qa_config: dict[str, str],
    backend_client: requests.Session,
) -> None:
    """Verify Sessions Hub clean initial state and creating/leaving a Sync Room."""
    nav = ShellNavPage(driver)
    sessions = SessionsPage(driver)

    nav.go_sessions()
    assert sessions.is_visible("Pass the Aux", timeout=6.0)
    assert sessions.is_visible("Sync Room", timeout=4.0)
    sessions.screenshot("18_sessions_hub")

    room_title = "Appium Sync Room"
    sessions.create_and_enter_room(room_title)
    time.sleep(0.8)
    sessions.screenshot("19_vox_room_live")

    resp = backend_client.get(f"{qa_config['backend_url']}/_qa/state", timeout=4)
    if resp.ok:
        rooms = resp.json().get("tables", {}).get("vox_live_sessions", [])
        assert any(
            r.get("title") == room_title for r in rooms
        ), "Expected created room synced in backend vox_live_sessions."

    sessions.leave_room()
    assert sessions.is_visible("Pass the Aux", timeout=6.0)
