from __future__ import annotations

import time
import allure
import pytest

from pages.app_pages import HomePage, PlayerPage, ShellNavPage


@allure.epic("VoxBuds E2E")
@allure.feature("Player, Queue & Lyrics")
@pytest.mark.player
def test_06_now_playing_queue_and_lyrics_flows(driver) -> None:
    """Verify Now Playing modal, Like toggle, Queue management, and Lyrics view."""
    nav = ShellNavPage(driver)
    player = PlayerPage(driver)
    home = HomePage(driver)

    nav.go_home()
    home.scroll_to_top(2)
    player.open_from_home_hero()
    time.sleep(0.8)
    player.screenshot("10_now_playing")

    player.toggle_play_pause()
    player.toggle_like()

    # Open Queue screen cleanly
    if player.is_visible("Queue", timeout=3.0):
        player.open_queue()
        assert player.is_visible("Queue", timeout=5.0)
        player.screenshot("11_queue_screen")
        player.close_subplayer()

    # Open Lyrics screen cleanly (handles either live lyrics or unavailable state)
    if player.is_visible("Lyrics", timeout=3.0):
        player.open_lyrics()
        assert player.is_visible("Lyrics", timeout=5.0) or player.is_visible(
            "Instrumental", timeout=3.0
        )
        player.screenshot("12_lyrics_screen")
        player.close_subplayer()

    player.close_now_playing()
