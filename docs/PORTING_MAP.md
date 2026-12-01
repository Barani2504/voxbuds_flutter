# VoxBuds Porting Map (React Prototype -> Flutter Android App)

This document maps every screen, shared component, motion primitive, and state/data module from the React prototype (`src/`) to the target Flutter clean-architecture workspace (`lib/` + `packages/vox_motion/`).

## 1. Navigation & Shell

| React Source | Target Flutter | Notes |
| --- | --- | --- |
| `src/iyU88ma32hEYGqiqEytQVy.prototype/index.tsx` (`Router`) | `lib/core/router/app_router.dart` (`go_router` + `StatefulShellRoute`) | Typed routes, deep-link handling for invite codes (`/i/:code`), shell route for 5 tabs. |
| `src/shared/components/Shell.tsx` (`Shell`, `TabBar`, `Sidebar`, `RightPanel`) | `lib/features/shell/presentation/vox_shell.dart` | **5 tabs reordered per spec**: `Home` \| `Search` \| `LIVE` (center, emphasized) \| `Chats` \| `Library`. Adaptive rail/sidebar on foldables & tablets. `VoxOrb` floats above tab bar. |
| `src/shared/components/VoxOrb.tsx` | `lib/features/player/presentation/widgets/vox_orb.dart` | Draggable edge-snapping circular player, solid Sodium progress stroke, tap -> `NowPlaying`, hold -> Feel Mode / quick actions + `CalmSwitch`. |
| `src/shared/components/SongMenu.tsx` | `lib/features/player/presentation/widgets/song_menu_sheet.dart` | Modal bottom sheet (`showModalBottomSheet`, radius `28`). |
| `src/shared/components/ProfileSheet.tsx` | `lib/features/profile/presentation/profile_sheet.dart` | Avatar sheet from Home/Chats top bar. |

## 2. v1.0 Screens (14 Core Flows)

| # | React Frame | Screen Name | Flutter Feature Path | Key Behavior & Redesign Changes |
| --- | --- | --- | --- | --- |
| 1 | `src/dDpCTM39kqxgqK982MTffG.frame` | Onboarding | `lib/features/onboarding/` | Splash, 3 intro slides, auth (email/phone/Google), genre & artist pickers + **invite-code join** landing both users in a pre-seeded Welcome Session with 5-song compatibility score and welcome animation. |
| 2 | `src/k3YYrFysJT8mgHVaPPGGRa.frame` | Home | `lib/features/home/` | Pull-to-Steer Mood Compass, Now Layer + Session Arc, From your chats bridge, Jump back in, Made for you, Live now, New releases + **Daily Drop** card/streak/weekly recap. Flat Listening Room surfaces (no `PrismGlass` or blurred blobs). |
| 3 | `src/bi3GkqYFirpdwssG5b9vnJ.frame` & `src/1aayaqktM1p5xWz5j9rBmh.frame` | NowPlaying + Lyrics | `lib/features/player/` | Flat dominant cover-art color backdrop (extracted in `compute()` isolate, cached). Cover/Vinyl toggle, `ScrubWave` with **Echo markers** in author crew color, playback speed, sleep timer, devices sheet, kinetic variable-font lyrics (`TextStyle.fontVariations` inside `RepaintBoundary`). |
| 4 | `src/gXghLKQ8CjdKDL5iwkzoRP.frame` | Queue | `lib/features/player/` | Now playing card, `ReorderableListView` + `Dismissible` user queue, context queue, Autoplay toggle. |
| 5 | `src/oS9nDyWFDd1QzYBiBiXNSc.frame` | Search | `lib/features/search/` | Search bar, debounced suggestions with highlight, filter pills, recent/trending, genre browse, voice/recognition overlays with graceful mic permission handling. |
| 6 | `src/1ukpDkX4sTC2iiKNrdrDYs.frame` & `src/ouoND6tLMfpJDsGfLECimf.frame` | Library + Playlist | `lib/features/library/` | List/grid toggle, sort, Liked Songs, Moods folder, Playlist detail with `ReorderableListView`, in-playlist search/sort, multi-select action bar, recommended tracks. |
| 7 | `src/7ybCshQ8kceusfCdS6rSDw.frame` | Chats | `lib/features/chats/` | Filter pills, search, multi-select bar, swipe actions (`Dismissible`/`flutter_slidable`), Archived/Locked views, New Chat sheet. Replace E2EE footer with accurate "Private" transport/at-rest wording. |
| 8 | `src/gAsiyN6VGcsrraDH9i85Ld.frame` (+ `components/`) | Conversation | `lib/features/chats/` | DM & group threads, song/track/playlist/voice/poll/event/viewOnce/sticker/gif/link bubbles, **Echoes** pinning & playback ring preview, `DropLayer` from/to Orb, `ContextPortal` player, `EqTyping`, reply/edit/pin/star/delete/info, TTL disappearing messages. |
| 9 | `src/3gpvg6sh9XtSJoskLUEha9.frame` & `src/acbjghUTuiVcZvNtGyk3yT.frame` | Contacts + AddFriend | `lib/features/contacts/` | Hashed contact sync opt-in (graceful denial), requests/blocked tabs, 8-char unambiguous expiring invite code, `SoundSigil` + share card export, QR (`qr_flutter` + `mobile_scanner`), deep link redeem. |
| 10 | `src/o8GoKzZwv6nYPdcLDZ2Rbb.frame` | Sessions Hub | `lib/features/sessions/` | Emphasized center `LIVE` tab. Pass the Aux & Sync Room launch, live rooms, upcoming reminders, recent history. |
| 11 | `src/doS1CdQ5L673qLPtomtkwe.frame` | VoxRoom | `lib/features/sessions/` | Pass the Aux circle + Sync Room vote queue, **full-screen host crew-color takeover**, `PresenceOrb` drift, RTDB host-authoritative sync engine (`250ms` seek / `<=2%` speed nudge), room chat, floating reactions. |
| 12 | `src/8Woa6DE5zceipEgRtdRnL3.frame` | Settings | `lib/features/settings/` | `CalmSwitch` + motion reason banner, haptics, Low Power, Focus Flow, Day/Night theme, audio quality, crossfade, social privacy, in-app feedback, Terms/Privacy Policy, **in-app account deletion**. |
| 13 | `src/tcX6jK5DwGip8TAoKxuBD7.frame` + `ProfileSheet.tsx` | Profile + Sheet | `lib/features/profile/` | Profile header, listening stats, public playlists, `ProfileSheet` quick jump. |
| 14 | `src/3CP9KUdfmqki3fxPEXCac3.frame` | System States | `lib/features/system_states/` | Loading shimmers, offline mode, error recovery, empty library, no search results. |

## 3. Motion Engine & Demo (`packages/vox_motion`)

| React Motion Source | Target in `packages/vox_motion` | Tier & Notes |
| --- | --- | --- |
| `src/shared/motion/tokens.ts` | `lib/src/tokens.dart` | `VoxMotionDurations`, `VoxMotionSprings`, `VoxMotionCurves`, `CalmLevel`, `BeatClock` math (`beatAt`, `pulse`, `safeBeatDivisor <= 2.5 Hz`). |
| `src/shared/motion/useVox.ts` | `lib/src/beat_clock.dart`, `lib/src/motion_level.dart` | `Ticker` + `ValueNotifier` via Riverpod; `MotionLevel` combining user Calm Switch + `MediaQuery.disableAnimations` + `battery_plus` + Focus Flow + `FrameBudgetMonitor`. |
| `src/shared/motion/DropLayer.tsx` + `drop.ts` | `lib/src/drop_layer.dart` | **Tier 1**: Overlay + `CustomPainter` / `FragmentProgram` metaball droplets in flat crew color. |
| `src/shared/motion/ContextPortal.tsx` | `lib/src/context_portal.dart` | **Tier 1**: Custom route / `OverlayEntry` tweening an `RRect` clip from source widget's global rect. |
| `src/shared/motion/PresenceOrb.tsx` | `lib/src/presence_orb.dart` | **Tier 1**: Beat-synced lean & drift inside live rooms + surge pulse on react/speak. |
| `src/shared/motion/EqTyping.tsx` | `lib/src/eq_typing.dart` | **Tier 1**: 3-bar typing equalizer synced to typer's BPM (or calm sway). |
| `src/shared/motion/RingBurst.tsx` + `Ticks` | `lib/src/ring_burst.dart`, `lib/src/echo_ticks.dart` | **Tier 1**: Echo-ripple read ticks and reaction rings. |
| `src/shared/motion/CalmSwitch.tsx` | `lib/src/calm_switch.dart` | **Tier 1**: 3-state selector (`Full` / `Gentle` / `Still`) with stricter-wins reason indicator. |
| `src/shared/motion/SingingWave.tsx` | `lib/src/singing_wave.dart` | **Tier 2**: Voice note animated bar reveal & tap-to-seek ripple. |
| `src/shared/components/MoodCompass.tsx` | `lib/src/mood_compass.dart`, `lib/src/session_arc.dart` | **Tier 2**: Lagoon -> Marigold -> Persimmon mood ramp + Y lightness shift + 600ms Mood-Morph. |
| `src/shared/motion/ScrubWave.tsx` | `lib/src/scrub_wave.dart` | **Tier 3** (Remote Config gated, Full only): Scrub trails + waveform with Echo markers. |
| `src/shared/motion/PrismGlass.tsx` | **REMOVED** | Dropped per Listening Room flat-color anti-template rules. |
| `src/vmDemo.frame/index.tsx` | `packages/vox_motion/example/lib/main.dart` | Interactive showcase for Pull-to-Steer, Drop-to-Send, Presence Drift, Calm Switch. |

## 4. State, Data & Theme

| React Source | Target Flutter | Notes |
| --- | --- | --- |
| `src/shared/store.tsx` | Feature Riverpod `Notifier`s (`player_controller.dart`, `queue_controller.dart`, `settings_controller.dart`, etc.) | Split monolithic context into feature-scoped providers + `Result<T, VoxError>` sealed types. |
| `src/shared/data.ts` & `src/shared/chatData.ts` | `lib/features/*/data/mock_*_repository.dart` (labelled `MOCKED`) | Seeded fake repositories behind domain interfaces before Firebase (Phase 3/4) & `just_audio` (Phase 2). |
| `src/iyU88ma32hEYGqiqEytQVy.prototype/index.css` | `lib/core/theme/vox_theme.dart` (`VoxColors`, `VoxType`, `VoxMotionTheme`) | Old Tailwind dark-violet/glass tokens replaced with "Listening Room" Day/Night tokens, Crew colors + glyphs, and bundled `Bricolage Grotesque` + `Instrument Sans`. |
