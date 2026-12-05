from __future__ import annotations

import time
from appium.webdriver.common.appiumby import AppiumBy
from pages.base_page import BasePage


class ShellNavPage(BasePage):
    """Bottom 5-tab navigation shell (`Home | Explore | Chats | Library | Sessions`)."""

    def go_home(self) -> None:
        self.tap_text("Home")

    def go_explore(self) -> None:
        self.tap_text("Explore")

    def go_chats(self) -> None:
        self.tap_text("Chats")

    def go_library(self) -> None:
        self.tap_text("Library")

    def go_sessions(self) -> None:
        self.tap_text("Sessions")


class HomePage(BasePage):
    """Home hub: Mood Compass, Daily Drop, Live Mixes, and Active Rooms."""

    def open_search(self) -> None:
        self.tap_accessibility_or_text("Search")

    def open_profile_sheet(self) -> None:
        self.tap_accessibility_or_text("Open profile")

    def open_daily_drop_recap(self) -> None:
        self.scroll_to_text("Daily Drop")
        self.tap_text("Recap")

    def close_dialog_if_open(self) -> None:
        self.tap_if_present("Close", timeout=2.0)


class ExploreSearchPage(BasePage):
    """Explore discovery hub, Search screen, and Artist profile screen."""

    def open_search_from_explore(self) -> None:
        self.tap_text("Artists, songs, Buds, channels")

    def search_query(self, query: str) -> None:
        self.enter_text_field("Search songs", query, fallback_index=0)
        time.sleep(2.5)

    def clear_search(self) -> None:
        self.tap_if_present("Clear search", timeout=2.5)

    def tap_genre_card(self, genre_name: str) -> None:
        self.scroll_to_text(genre_name)
        self.tap_text(genre_name)

    def play_first_search_result(self) -> None:
        # Tap the first SongRow result card below the filter pills
        songs = self.driver.find_elements(
            AppiumBy.XPATH, "//android.view.View[@clickable='true' and @content-desc!='']"
        )
        # Skip back/clear buttons cleanly; fallback to center-row tap if needed
        for el in songs:
            desc = (el.get_attribute("content-desc") or "").lower()
            if "," in desc and "filter" not in desc and "back" not in desc:
                el.click()
                return
        size = self.driver.get_window_size()
        self.driver.tap([(size["width"] // 2, int(size["height"] * 0.42))])


class PlayerPage(BasePage):
    """Now Playing, Cover/Vinyl toggle, Like heart, Echo pins, Queue, & Lyrics."""

    def open_from_home_hero(self) -> None:
        self.scroll_to_top(2)
        if not self.tap_if_present("Pick up where you left off", timeout=2.5):
            self.tap_if_present("Playing now", timeout=2.5)

    def toggle_play_pause(self) -> None:
        if not self.tap_if_present("Pause", timeout=2.0):
            self.tap_if_present("Play", timeout=2.0)

    def toggle_like(self) -> None:
        if not self.tap_if_present("Like", timeout=2.0):
            self.tap_if_present("Unlike", timeout=2.0)

    def open_queue(self) -> None:
        self.tap_accessibility_or_text("Queue")

    def open_lyrics(self) -> None:
        self.tap_accessibility_or_text("Lyrics")

    def close_subplayer(self) -> None:
        if not self.tap_if_present("Back to player", timeout=2.0):
            self.tap_if_present("Back", timeout=2.0)

    def close_now_playing(self) -> None:
        self.tap_if_present("Close player", timeout=2.5)


class ChatsSocialPage(BasePage):
    """Chats hub, New Chat sheet, DM Conversation, Contacts & Add Friend Sigil."""

    def open_new_chat_sheet(self) -> None:
        self.tap_accessibility_or_text("New chat")

    def open_add_friend_from_header(self) -> None:
        self.tap_accessibility_or_text("Add friend")

    def test_sound_sigil_validation_and_back(self) -> None:
        self.wait_for_text("Your Sound Sigil invite")
        self.screenshot("08_add_friend_sound_sigil")
        self.scroll_to_text("Redeem")
        # Try invalid invite code containing ambiguous chars 0/1/O/I
        self.enter_text_field("8-char", "0O1ILXYZ", fallback_index=0)
        self.tap_text("Redeem")
        self.wait_for_text("unambiguous", timeout=4.0)
        self.back()

    def start_dm_with_backend_user(self, name: str) -> None:
        self.open_new_chat_sheet()
        self.wait_for_text("Registered Listeners", timeout=6.0)
        self.tap_text(name, timeout=6.0)

    def send_chat_message(self, body: str) -> None:
        self.enter_text_field("Message", body, fallback_index=0)
        self.tap_if_present("Send", timeout=3.0)
        time.sleep(0.5)


class LibraryPage(BasePage):
    """Library filters, Create Playlist screen, and Playlist view."""

    def open_create_playlist(self) -> None:
        self.tap_accessibility_or_text("Create playlist")
        self.wait_for_text("New playlist")

    def create_playlist(self, title: str, privacy_label: str = "Public") -> None:
        self.enter_text_field("My playlist", title, fallback_index=0)
        self.scroll_to_text(privacy_label)
        self.tap_text(privacy_label)
        self.scroll_to_text("Create playlist")
        self.tap_text("Create playlist")
        self.wait_for_text(title, timeout=8.0)


class SessionsPage(BasePage):
    """Sessions Hub, Create Room bottom sheet, and VoxRoom interactive controls."""

    def open_create_room_sheet(self) -> None:
        self.tap_text("Go live")

    def create_and_enter_room(self, room_title: str) -> None:
        self.open_create_room_sheet()
        self.enter_text_field("Room title", room_title, fallback_index=0)
        self.tap_text("Open room", timeout=5.0)
        self.wait_for_text(room_title, timeout=10.0)

    def leave_room(self) -> None:
        if not self.tap_if_present("Leave", timeout=3.0):
            self.back()


class ProfileSettingsPage(BasePage):
    """Profile Sheet, Profile screen, Edit dialog, Settings toggles, & Sign Out."""

    def open_profile_from_sheet(self) -> None:
        self.tap_text("View profile")
        self.wait_for_text("minutes listened")

    def edit_profile_name(self, new_name: str, new_bio: str) -> None:
        self.tap_text("Edit profile", timeout=4.0)
        self.enter_text_field("Display name", new_name, fallback_index=0)
        self.enter_text_field("Bio", new_bio, fallback_index=1)
        self.tap_text("Save")
        self.wait_for_text(new_name, timeout=6.0)

    def open_settings_from_profile(self) -> None:
        self.tap_accessibility_or_text("Settings")
        self.wait_for_text("Motion")

    def sign_out_from_profile_sheet(self) -> None:
        self.tap_text("Sign out")
        self.wait_for_text("Welcome back", timeout=8.0)
