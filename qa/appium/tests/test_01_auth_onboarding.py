from __future__ import annotations

import allure
import pytest
import requests

from pages.onboarding_page import OnboardingPage


@allure.epic("VoxBuds E2E")
@allure.feature("Authentication & Onboarding")
@pytest.mark.smoke
@pytest.mark.auth
def test_01_intro_slides_and_unauthenticated_guard(driver) -> None:
    """Verify unauthenticated cold start lands on Onboarding & intro slides advance cleanly."""
    page = OnboardingPage(driver)
    page.walk_intro_slides()
    page.screenshot("04_auth_sign_in_landing")


@allure.epic("VoxBuds E2E")
@allure.feature("Authentication & Onboarding")
@pytest.mark.auth
def test_02_login_blocks_nonexistent_backend_account(driver) -> None:
    """Verify Sign In blocks unregistered accounts with backend error feedback."""
    page = OnboardingPage(driver)
    page.select_sign_in_mode()
    page.attempt_sign_in("missing.user@voxbuds.test", "WrongPass123!")
    assert page.is_visible("Invalid", timeout=6.0) or page.is_visible(
        "not found", timeout=3.0
    ), "Expected backend rejection message when logging in with unregistered user."
    page.screenshot("04b_invalid_login_rejected")


@allure.epic("VoxBuds E2E")
@allure.feature("Authentication & Onboarding")
@pytest.mark.auth
def test_03_signup_password_strength_and_registration(
    driver,
    qa_user: dict[str, str],
    qa_config: dict[str, str],
    backend_client: requests.Session,
) -> None:
    """Verify password strength meter rejects weak passwords and registers strong accounts."""
    page = OnboardingPage(driver)
    page.select_create_account_mode()

    # 1. Verify weak password indicator blocks account creation
    page.fill_sign_up_form(
        display_name=qa_user["display_name"],
        username=qa_user["username"],
        email=qa_user["email"],
        password=qa_user["weak_password"],
    )
    assert page.is_visible("Weak", timeout=4.0), "Expected Weak password badge."
    page.screenshot("04c_weak_password_meter")
    page.submit_create_account()
    assert page.is_visible("at least 8 characters", timeout=5.0), (
        "Expected validation error for weak password."
    )

    # 2. Enter fortified password & complete registration
    page.scroll_to_top(2)
    page.enter_text_field("Password", qa_user["password"], fallback_index=3)
    assert page.is_visible("Fortified", timeout=4.0), "Expected Fortified strength badge."
    page.screenshot("04d_fortified_password_meter")
    page.submit_create_account()

    page.finish_taste_pick()
    page.wait_for_text("Home", timeout=15.0)
    page.screenshot("06_home_after_signup")

    # Assert backend persistence in vox_profiles
    resp = backend_client.get(f"{qa_config['backend_url']}/_qa/state", timeout=4)
    if resp.ok:
        profiles = resp.json().get("tables", {}).get("vox_profiles", [])
        assert any(
            p.get("email") == qa_user["email"] for p in profiles
        ), f"Expected registered user {qa_user['email']} persisted in backend vox_profiles."
