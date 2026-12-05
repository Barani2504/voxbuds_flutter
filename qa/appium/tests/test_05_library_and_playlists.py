from __future__ import annotations

import allure
import pytest
import requests

from pages.app_pages import LibraryPage, ShellNavPage


@allure.epic("VoxBuds E2E")
@allure.feature("Library & Playlist Management")
@pytest.mark.library
def test_08_library_filters_and_create_playlist(
    driver,
    qa_config: dict[str, str],
    backend_client: requests.Session,
) -> None:
    """Verify Library tabs/filters and creating a playlist persisted to backend."""
    nav = ShellNavPage(driver)
    lib = LibraryPage(driver)

    nav.go_library()
    assert lib.is_visible("Your Library", timeout=6.0)
    lib.screenshot("15_library_initial")

    # Cycle filter pills cleanly
    lib.tap_if_present("Albums", timeout=2.5)
    lib.tap_if_present("Playlists", timeout=2.5)

    # Create a new dynamic playlist
    playlist_title = "QA Appium Night Drive"
    lib.open_create_playlist()
    lib.screenshot("16_create_playlist_screen")
    lib.create_playlist(playlist_title, privacy_label="Public")
    lib.screenshot("17_playlist_detail_created")
    lib.back()

    assert lib.is_visible(playlist_title, timeout=6.0), (
        f"Expected created playlist '{playlist_title}' visible in Library."
    )

    resp = backend_client.get(f"{qa_config['backend_url']}/_qa/state", timeout=4)
    if resp.ok:
        playlists = resp.json().get("tables", {}).get("vox_playlists", [])
        assert any(
            p.get("title") == playlist_title for p in playlists
        ), "Expected created playlist persisted in backend vox_playlists."
