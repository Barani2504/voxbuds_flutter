# VoxBuds Appium 2 E2E Test Suite (Android CI & Portfolio Showcase)

Automated end-to-end mobile QA suite built with **Appium 2**, **UiAutomator2**, **Python + Pytest**, **Page Object Model (POM)**, **Allure**, and **GitHub Actions Android Emulator CI**.

## Architecture

- `pages/base_page.py`: Reusable Flutter Accessibility (`content-desc` / `text` / `EditText`) locator layer, explicit `WebDriverWait` helpers, W3C touch swipe scrolling, and Allure screenshot attachment utilities.
- `pages/onboarding_page.py` & `pages/app_pages.py`: Modular Page Objects mapping every core feature flow (`Onboarding`, `ShellNav`, `Home`, `Explore & Search`, `Now Playing / Queue / Lyrics`, `Chats / Contacts / Sound Sigil`, `Library / Playlists`, `Sessions / VoxRoom`, `Profile & Settings`).
- `mock_server/supabase_e2e_server.py`: Ephemeral local GoTrue + PostgREST server bridged into the Android Emulator via `adb reverse tcp:54321 tcp:54321` so unmodified APKs run real HTTP authentication & CRUD sync cleanly even in secretless CI runners.
- `conftest.py`: Appium 2 `UiAutomator2Options` driver lifecycle, dynamic timestamped QA test user fixtures, backend DB assertion helpers, and automatic screenshot + XML page-source capture on test failures.

## End-to-End Test Matrix

| Suite | Coverage Highlights | Markers |
| :--- | :--- | :--- |
| `test_01_auth_onboarding.py` | Cold-start auth redirect, negative login against missing backend user, animated Password Strength rules (`Weak` -> `Fortified`), Sign Up + `vox_profiles` persistence | `smoke`, `auth` |
| `test_02_home_and_discovery.py` | Dynamic user greeting, Daily Drop Recap modal, Explore genres, Live API search (`Arijit Singh`) & track selection | `smoke`, `discovery` |
| `test_03_player_lyrics_queue.py` | Now Playing open/play/pause/like, Queue navigation, Lyrics screen checks | `player` |
| `test_04_chats_contacts_sigil.py` | Clean initial empty chats assertion (zero static fixtures), Sound Sigil invite code format rejection, real DM creation + message sync to `vox_chat_messages` | `social` |
| `test_05_library_and_playlists.py` | Library tab switching, Create Playlist flow, public playlist creation + `vox_playlists` DB sync | `library` |
| `test_06_live_sessions_voxroom.py` | Sessions Hub, creating/joining Sync Room (`VoxRoom`), `vox_live_sessions` persistence, room leave | `sessions` |
| `test_07_profile_settings_signout.py` | Profile edit dialog, Settings inspection, Sign Out redirect guard back to login, and valid credential re-login | `profile`, `auth` |

## Running Locally

1. Start Appium 2 (`npm install -g appium && appium driver install uiautomator2 && appium --relaxed-security`).
2. Start the optional E2E backend server + `adb reverse tcp:54321 tcp:54321` (or build against `.env` Supabase keys):
   ```powershell
   python qa/appium/mock_server/supabase_e2e_server.py
   ```
3. Build or install the APK on a connected device/emulator (`RZCY228EMAH` or `emulator-5554`):
   ```powershell
   flutter build apk --flavor dev --debug --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_ANON_KEY=e2e_anon_key
   ```
4. Execute tests and open HTML / Allure reports:
   ```powershell
   pip install -r qa/appium/requirements.txt
   cd qa/appium
   pytest --html=reports/appium-report.html --self-contained-html --alluredir=reports/allure-results
   ```

## GitHub Actions CI

Triggered automatically on push/PR to `main` and manually via `workflow_dispatch` in [`.github/workflows/appium_e2e.yml`](../../.github/workflows/appium_e2e.yml). Uploads:
- Self-contained Pytest HTML report (`appium-report.html`)
- JUnit XML report (`junit-results.xml`)
- Step-by-step PNG screenshots + Allure Results (`allure-results`)
- Markdown Pass/Fail summary rendered directly in the GitHub Actions run Summary tab.
