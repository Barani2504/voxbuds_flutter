from __future__ import annotations

import time
from pages.base_page import BasePage


class OnboardingPage(BasePage):
    """Page Object for Onboarding slides, Sign In, Sign Up & Password Strength UI."""

    def skip_intro_to_auth(self) -> None:
        if self.is_visible("Skip", timeout=8.0):
            self.tap_text("Skip")
        self.wait_for_text("Sign in")

    def walk_intro_slides(self) -> None:
        self.wait_for_text("Listen with your people")
        self.screenshot("01_onboarding_slide_1")
        self.tap_text("Next")
        self.wait_for_text("Pin Echoes")
        self.screenshot("02_onboarding_slide_2")
        self.tap_text("Next")
        self.wait_for_text("Daily Drop ritual")
        self.screenshot("03_onboarding_slide_3")
        self.tap_text("Get started")
        self.wait_for_text("Welcome back")

    def select_sign_in_mode(self) -> None:
        self.tap_text("Sign in")
        self.wait_for_text("Welcome back")

    def select_create_account_mode(self) -> None:
        self.tap_text("Create account")
        self.wait_for_text("Create your account")

    def attempt_sign_in(self, email: str, password: str) -> None:
        self.enter_text_field("Email address", email, fallback_index=0)
        self.enter_text_field("Password", password, fallback_index=1)
        # Tap bottom Submit CTA rather than top Sign In segmented tab
        self.tap_last_text("Sign in", timeout=6.0)
        time.sleep(0.8)

    def fill_sign_up_form(
        self,
        *,
        display_name: str,
        username: str,
        email: str,
        password: str,
        invite_code: str = "",
    ) -> None:
        self.enter_text_field("Display name", display_name, fallback_index=0)
        self.enter_text_field("Handle", username, fallback_index=1)
        self.enter_text_field("Email address", email, fallback_index=2)
        self.enter_text_field("Password", password, fallback_index=3)
        if invite_code:
            self.scroll_to_text("Friend invite code")
            self.enter_text_field("Friend invite code", invite_code, fallback_index=4)

    def submit_create_account(self) -> None:
        self.scroll_to_text("Create account & continue")
        self.tap_text("Create account & continue")

    def finish_taste_pick(self) -> None:
        self.wait_for_text("Pick up to 5 tracks", timeout=15.0)
        self.screenshot("05_onboarding_taste_pick")
        if self.is_visible("Enter VoxBuds", timeout=3.0):
            self.tap_text("Enter VoxBuds")
            return
        # Live tracks loaded: pick the first card above Finish setup to enable button
        size = self.driver.get_window_size()
        self.driver.tap([(size["width"] // 2, int(size["height"] * 0.28))])
        time.sleep(0.4)
        self.tap_text("Finish setup", timeout=6.0)
