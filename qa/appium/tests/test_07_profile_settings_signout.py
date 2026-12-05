from __future__ import annotations

import allure
import pytest

from pages.app_pages import HomePage, ProfileSettingsPage, ShellNavPage
from pages.onboarding_page import OnboardingPage


@allure.epic("VoxBuds E2E")
@allure.feature("Profile, Settings & Session Lifecycle")
@pytest.mark.profile
@pytest.mark.auth
def test_10_profile_edit_settings_signout_and_relogin(
    driver,
    qa_user: dict[str, str],
) -> None:
    """Verify Profile update, Settings controls, Sign Out auth guard, and valid re-login."""
    nav = ShellNavPage(driver)
    home = HomePage(driver)
    prof = ProfileSettingsPage(driver)
    onboarding = OnboardingPage(driver)

    nav.go_home()
    home.open_profile_sheet()
    prof.screenshot("20_profile_sheet")
    prof.open_profile_from_sheet()
    prof.screenshot("21_profile_screen")

    updated_name = f"{qa_user['display_name']} Verified"
    prof.edit_profile_name(updated_name, "Appium automated QA verification profile.")
    prof.screenshot("22_profile_edited")

    prof.open_settings_from_profile()
    assert prof.is_visible("Low Power", timeout=4.0) or prof.is_visible(
        "Haptics", timeout=4.0
    )
    prof.screenshot("23_settings_screen")
    prof.back()  # back to profile
    prof.back()  # back to home

    # Sign out via Profile Sheet and verify auth guard forces /onboarding
    home.open_profile_sheet()
    prof.sign_out_from_profile_sheet()
    prof.screenshot("24_signed_out_redirected_to_auth")

    # Verify re-login succeeds with valid registered backend credentials
    onboarding.select_sign_in_mode()
    onboarding.attempt_sign_in(qa_user["email"], qa_user["password"])
    onboarding.wait_for_text("Home", timeout=15.0)
    onboarding.screenshot("25_relogin_verified_home")
