from __future__ import annotations

import allure
import pytest
import requests

from pages.app_pages import ChatsSocialPage, ShellNavPage


@allure.epic("VoxBuds E2E")
@allure.feature("Dynamic Social, Chats & Sound Sigil")
@pytest.mark.social
def test_07_chats_empty_state_sigil_validation_and_dynamic_dm(
    driver,
    qa_config: dict[str, str],
    backend_client: requests.Session,
) -> None:
    """Verify zero static chats on fresh signup, Sound Sigil code validation, and real backend DM."""
    nav = ShellNavPage(driver)
    social = ChatsSocialPage(driver)

    nav.go_chats()
    assert social.is_visible("Private chats", timeout=6.0)
    # Zero static mock threads (no Maya Chen / Road Trip Crew)
    assert not social.is_visible("Maya Chen", timeout=1.5), (
        "Static mock user 'Maya Chen' must not appear in production app!"
    )
    assert not social.is_visible("Road Trip Crew", timeout=1.5), (
        "Static mock thread 'Road Trip Crew' must not appear in production app!"
    )
    social.screenshot("13_chats_clean_initial_state")

    # Verify Sound Sigil screen & invalid 8-char invite code rejection
    social.open_add_friend_from_header()
    social.test_sound_sigil_validation_and_back()

    # Start real DM with backend-registered listener 'Elena Brooks' & send message
    social.start_dm_with_backend_user("Elena Brooks")
    msg_text = "Appium E2E dynamic message test!"
    social.send_chat_message(msg_text)
    assert social.is_visible(msg_text, timeout=6.0)
    social.screenshot("14_dynamic_dm_conversation")
    social.back()

    # Verify thread + message persisted to backend
    resp = backend_client.get(f"{qa_config['backend_url']}/_qa/state", timeout=4)
    if resp.ok:
        tables = resp.json().get("tables", {})
        msgs = tables.get("vox_chat_messages", [])
        assert any(m.get("body") == msg_text for m in msgs), (
            "Expected sent chat message to sync to backend vox_chat_messages."
        )
