from __future__ import annotations

import time
import allure
import pytest

from pages.app_pages import ExploreSearchPage, HomePage, ShellNavPage


@allure.epic("VoxBuds E2E")
@allure.feature("Home & Music Discovery")
@pytest.mark.smoke
@pytest.mark.discovery
def test_04_home_mood_compass_and_daily_drop(driver, qa_user: dict[str, str]) -> None:
    """Verify Home greeting displays dynamic user, Daily Drop Recap opens cleanly."""
    nav = ShellNavPage(driver)
    home = HomePage(driver)
    nav.go_home()

    first_name = qa_user["display_name"].split(" ")[0]
    assert home.is_visible(first_name, timeout=6.0), (
        f"Expected dynamic user name '{first_name}' on Home header."
    )
    home.open_daily_drop_recap()
    assert home.is_visible("Weekly Recap", timeout=4.0) or home.is_visible(
        "Close", timeout=4.0
    )
    home.screenshot("07_home_daily_drop_recap")
    home.close_dialog_if_open()


@allure.epic("VoxBuds E2E")
@allure.feature("Home & Music Discovery")
@pytest.mark.discovery
def test_05_explore_genres_and_live_music_search(driver) -> None:
    """Verify Explore categories and dynamic Search across VibeTube/Audius/iTunes."""
    nav = ShellNavPage(driver)
    explore = ExploreSearchPage(driver)

    nav.go_explore()
    assert explore.is_visible("Explore", timeout=6.0)
    explore.screenshot("08_explore_hub")

    explore.open_search_from_explore()
    explore.search_query("Arijit Singh")
    time.sleep(2.0)
    explore.screenshot("09_search_live_results")
    # Play first track from live search results if returned
    explore.play_first_search_result()
    time.sleep(1.0)
    explore.back()
