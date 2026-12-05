from __future__ import annotations

import time
from pathlib import Path

import allure
from appium.webdriver.common.appiumby import AppiumBy
from appium.webdriver.webdriver import WebDriver
from selenium.common.exceptions import (
    NoSuchElementException,
    StaleElementReferenceException,
    TimeoutException,
)
from selenium.webdriver.common.action_chains import ActionChains
from selenium.webdriver.common.actions import interaction
from selenium.webdriver.common.actions.action_builder import ActionBuilder
from selenium.webdriver.common.actions.pointer_input import PointerInput
from selenium.webdriver.support.ui import WebDriverWait

SCREENSHOTS_DIR = Path(__file__).resolve().parent.parent / "reports" / "screenshots"
SCREENSHOTS_DIR.mkdir(parents=True, exist_ok=True)


class BasePage:
    """Shared Appium UiAutomator2 helpers tuned for Flutter Accessibility Semantics."""

    def __init__(self, driver: WebDriver, timeout: float = 14.0) -> None:
        self.driver = driver
        self.timeout = timeout

    def screenshot(self, label: str) -> Path:
        SCREENSHOTS_DIR.mkdir(parents=True, exist_ok=True)
        path = SCREENSHOTS_DIR / f"{label}.png"
        self.driver.save_screenshot(str(path))
        allure.attach.file(
            str(path),
            name=label,
            attachment_type=allure.attachment_type.PNG,
        )
        return path

    @staticmethod
    def _xpath_escape(value: str) -> str:
        if '"' not in value:
            return f'"{value}"'
        if "'" not in value:
            return f"'{value}'"
        parts = value.split('"')
        return "concat(" + ', \'"\', '.join(f'"{p}"' for p in parts) + ")"

    def wait_for_text(self, text: str, timeout: float | None = None):
        wait_sec = timeout or self.timeout
        escaped = self._xpath_escape(text)
        xpath = (
            f"//*["
            f"contains(@content-desc, {escaped}) or "
            f"contains(@text, {escaped})"
            f"]"
        )
        return WebDriverWait(
            self.driver,
            wait_sec,
            ignored_exceptions=(StaleElementReferenceException,),
        ).until(lambda d: d.find_element(AppiumBy.XPATH, xpath))

    def wait_for_exact_accessibility(self, label: str, timeout: float | None = None):
        wait_sec = timeout or self.timeout
        return WebDriverWait(
            self.driver,
            wait_sec,
            ignored_exceptions=(StaleElementReferenceException,),
        ).until(lambda d: d.find_element(AppiumBy.ACCESSIBILITY_ID, label))

    def is_visible(self, text: str, timeout: float = 3.0) -> bool:
        try:
            self.wait_for_text(text, timeout=timeout)
            return True
        except TimeoutException:
            return False

    def tap_text(self, text: str, timeout: float | None = None) -> None:
        el = self.wait_for_text(text, timeout=timeout)
        el.click()

    def tap_last_text(self, text: str, timeout: float | None = None) -> None:
        self.wait_for_text(text, timeout=timeout)
        escaped = self._xpath_escape(text)
        xpath = (
            f"//*["
            f"contains(@content-desc, {escaped}) or "
            f"contains(@text, {escaped})"
            f"]"
        )
        matches = self.driver.find_elements(AppiumBy.XPATH, xpath)
        if not matches:
            raise NoSuchElementException(f"No element matching '{text}'.")
        matches[-1].click()

    def tap_accessibility_or_text(self, label: str, timeout: float | None = None) -> None:
        wait_sec = timeout or self.timeout
        try:
            el = WebDriverWait(self.driver, min(3.0, wait_sec)).until(
                lambda d: d.find_element(AppiumBy.ACCESSIBILITY_ID, label)
            )
            el.click()
            return
        except TimeoutException:
            pass
        self.tap_text(label, timeout=wait_sec)

    def tap_if_present(self, text: str, timeout: float = 2.0) -> bool:
        try:
            self.tap_text(text, timeout=timeout)
            return True
        except TimeoutException:
            return False

    def enter_text_field(
        self,
        hint_or_label: str,
        value: str,
        *,
        fallback_index: int | None = None,
        clear_first: bool = True,
    ) -> None:
        escaped = self._xpath_escape(hint_or_label)
        xpath = (
            f"//android.widget.EditText["
            f"contains(@hint, {escaped}) or "
            f"contains(@text, {escaped}) or "
            f"contains(@content-desc, {escaped})"
            f"]"
        )
        el = None
        try:
            el = WebDriverWait(self.driver, 6.0).until(
                lambda d: d.find_element(AppiumBy.XPATH, xpath)
            )
        except TimeoutException:
            edits = self.driver.find_elements(AppiumBy.CLASS_NAME, "android.widget.EditText")
            if fallback_index is not None and 0 <= fallback_index < len(edits):
                el = edits[fallback_index]
            elif len(edits) == 1:
                el = edits[0]
            else:
                raise NoSuchElementException(
                    f"Could not locate EditText for '{hint_or_label}' among {len(edits)} fields."
                )
        el.click()
        if clear_first:
            try:
                el.clear()
            except Exception:
                pass
        el.send_keys(value)
        self.hide_keyboard()

    def hide_keyboard(self) -> None:
        try:
            self.driver.hide_keyboard()
        except Exception:
            pass

    def swipe_vertical(self, start_ratio: float = 0.78, end_ratio: float = 0.25, duration_ms: int = 450) -> None:
        size = self.driver.get_window_size()
        x = size["width"] // 2
        y1 = int(size["height"] * start_ratio)
        y2 = int(size["height"] * end_ratio)
        actions = ActionChains(self.driver)
        actions.w3c_actions = ActionBuilder(
            self.driver, mouse=PointerInput(interaction.POINTER_TOUCH, "touch")
        )
        actions.w3c_actions.pointer_action.move_to_location(x, y1)
        actions.w3c_actions.pointer_action.pointer_down()
        actions.w3c_actions.pointer_action.pause(duration_ms / 1000.0)
        actions.w3c_actions.pointer_action.move_to_location(x, y2)
        actions.w3c_actions.pointer_action.release()
        actions.perform()
        time.sleep(0.3)

    def scroll_to_text(self, text: str, max_swipes: int = 6):
        for _ in range(max_swipes):
            if self.is_visible(text, timeout=1.5):
                return self.wait_for_text(text, timeout=2.0)
            self.swipe_vertical()
        return self.wait_for_text(text, timeout=3.0)

    def scroll_to_top(self, swipes: int = 4) -> None:
        for _ in range(swipes):
            self.swipe_vertical(start_ratio=0.25, end_ratio=0.82, duration_ms=320)

    def back(self) -> None:
        self.driver.back()
        time.sleep(0.4)
