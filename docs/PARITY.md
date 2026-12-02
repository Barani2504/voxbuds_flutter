# React Prototype -> Flutter Visual & Motion Parity (`docs/PARITY.md`)

**Design System:** Midnight Violet Glass (Dark Hero, default) & Lavender Mist (Light, secondary)  
**Viewport Standard:** `390 x 844` logical px (`2.0x` DPR)

---

## 1. Tailwind-to-Flutter Mapping (Reusable Primitives)

| React / Tailwind / CSS Recipe (`index.css`, `shared/`) | Flutter Implementation (`packages/vox_motion`, `lib/core/theme`) |
| --- | --- |
| `--vb-void: #07070d`, `--vb-bg: #0b0b12`, `--vb-surface: #13131d`, `--vb-raised: #1b1b28`, `--vb-ink: #f5f3ff`, `--vb-muted: #b3aed2` | `VoxColors` (`VoxPalette.voidBg`, `bg`, `indigoWash`, `surface`, `raised`, `ink`, `muted`, `faint`, `brand`, `lavender`, `paleLavender`, `magenta`, `pink`, `orchid`, `cyan`, `amber`) |
| Light `--vb-bg: #f4f1ff`, `--vb-ink: #17122b`, `--vb-accent: #6d28d9` | `VoxColors.day()` ("Lavender Mist", verified WCAG AA via `test/contrast_test.dart`) |
| `bg-black/45 backdrop-blur` (pills, overlays) | `VoxGlass.pill(darkOverlay: true, blurSigma: 12, borderRadius: 999)` |
| `bg-white/10 backdrop-blur` | `VoxGlass(blurSigma: 22)` (`white 8%` + `violet 6%` tint + 1px specular border + top inner gloss + micro-noise grain) |
| `bg-surface/70..92 backdrop-blur-xl` (headers, nav bar, sheets) | `VoxGlass.surface(blurSigma: 24, scrimOpacity: 0.78..0.90)` |
| Readability over bright cover/orb (`>= 55%` scrim) | `VoxGlass.readable(scrimOpacity: 0.78)` |
| `PrismGlass.tsx` tilt specular + chromatic dispersion | `PrismGlass` (`sensors_plus` accelerometer tilt stream via `createSafeTiltStream()` + pointer drag, 3D perspective capped to `CalmLevel.full`) |
| Ambient drifting 3-orb backdrop wash + album tint | `AuroraBackdrop` (`#7C3AED` 35%, `#EC4899` 18%, `#22D3EE` 11%; NowPlaying & Lyrics blend cover art dominant pigment 60% into Violet in `compute()` isolate) |
| `.vb-grad` (`#7c3aed -> #ec4899 -> #22d3ee`) & 3-stop Aurora CTA | `VoxAuroraButton` (`#7C3AED -> #6D28D9 -> #BE185D` + top gloss + violet glow `blurRadius: 24, 35%`), `VoxPalette.auroraCyanStops` |
| `Art.tsx` `Logo` (headphone arc + 5 tapered wave bars) | `VoxHeadphoneLogo` (`CustomPaint` arc & symmetrical wave bars + shader wordmark) |
| `Art.tsx` `Cover` (layered radial light pools + 5 `Motif` overlays) | `SonicFingerprintArt` (`_LayeredCoverPainter`: 8 jewel-toned palettes + 5 distinct motifs) |
| `lyrics` vertical mask (`transparent -> black 14% -> 80% -> transparent`) | `ShaderMask(blendMode: BlendMode.dstIn)` in `LyricsScreen` |
| `Vinyl` radial grooves | `_VinylGroovesPainter` (`CustomPaint` repeating radial grooves) in `NowPlayingScreen` |
| `Orbit / Dusk / Tide / Ink / Static` chat wallpapers | `_ChatWallpaperLayer` (`RadialGradient` exact alignments + `_StaticWallpaperPainter` 135 deg lines) in `ConversationScreen` |
| `MoodCompass` & `Mood` ramp | `moodRampColor` (`Cyan #22D3EE -> Violet #7C3AED -> Magenta #EC4899`) in `packages/vox_motion/lib/src/tokens.dart` |

---

## 2. Home Transformation (Before vs After vs React, `390x844`)

| Before Rescue (`Listening Room` flat Day) | After Rescue (`Midnight Violet Glass`) | After Rescue (`Lavender Mist` Light) | React Prototype Reference |
| --- | --- | --- | --- |
| ![Home Before](parity/home_before.png) | ![Home Flutter Dark](parity/home_flutter.png) | ![Home Flutter Light](parity/home_light_flutter.png) | ![Home React](parity/home_react.png) |

---

## 3. Priority Review Screen Parity (`390x844`)

### 3.1 Home (`k3YYrFysJT8mgHVaPPGGRa.frame/index.tsx` -> `lib/features/home/presentation/home_screen.dart`)
- **React Layout & Tokens:** Greeting + action icon pills + AV avatar -> PrismGlass Now Layer hero card (cover, title, waveform, Play CTA, Mood Compass + Session Arc curve) -> Horizontal `From your chats` bridges -> `Jump back in` -> `Live now`.
- **Flutter Implementation:** `HomeScreen` (`VoxHeadphoneLogo` header with **all dev strings removed**, `PrismGlass` Now Layer with `tiltStream` + compact Mood Compass + Session Arc presets, `VoxGlass.readable` Daily Drop card with tiny Amber streak icon + Aurora/Glass pills, Chat bridges, Jump back in, Daily Mix, Live now with Cyan signal dot).
- **Motion:** Drifting `AuroraBackdrop`, `PrismGlass` accelerometer/pointer tilt specular, `PressSquish`, `MoodCompass` radial steering, `AnimatedSize` full compass expansion.
- **Status / Gaps:** **Verified with `390x844` React vs Flutter screenshots above.** Minor difference: Flutter surfaces Daily Drop prominently directly beneath Now Layer per Hero spec (`(3) Daily Drop ritual`), whereas React prototype keeps Daily Drop tucked behind onboarding/notifications.
- **Screenshots:** `parity/home_flutter.png` (Dark) | `parity/home_light_flutter.png` (Light) | `parity/home_react.png` (React).

### 3.2 NowPlaying (`bi3GkqYFirpdwssG5b9vnJ.frame/index.tsx` -> `lib/features/player/presentation/now_playing_screen.dart`)
- **React Layout & Tokens:** Top context bar (`Playing from playlist`) -> Large cover/Vinyl art + `Vinyl` glass pill (`bg-black/45 backdrop-blur`) -> Title, artist, Pin Echo, Like -> Lossless/Crossfade pills -> Gradient `ScrubWave` + Echo pins -> Circular Play CTA + transport row -> Output device, Speed, Lyrics, Queue -> Bottom `Listening with ...` live room card.
- **Flutter Implementation:** `NowPlayingScreen` wrapped in cover-tinted `AuroraBackdrop` (`60%` Violet blend in `compute()` isolate), `PrismGlass` cover card, `_VinylGroovesPainter` spinning disc, `ScrubWave` Aurora/Cyan waveform + crew-gradient Echo markers + `RingBurst`, Aurora circular Play/Pause orb, `VoxGlass.surface` sheets (Echo pin, Devices, Speed, Audio quality).
- **Status / Gaps:** **Verified with `390x844` React vs Flutter screenshots.** Minor layout note: `Vinyl` toggle pill sits cleanly centered directly below the `PrismGlass` artwork rather than overlapping the bottom frame edge.

| NowPlaying (Flutter) | NowPlaying (React) |
| --- | --- |
| ![NowPlaying Flutter](parity/now_playing_flutter.png) | ![NowPlaying React](parity/now_playing_react.png) |

### 3.3 Lyrics (`1aayaqktM1p5xWz5j9rBmh.frame/index.tsx` -> `lib/features/player/presentation/lyrics_screen.dart`)
- **React Layout & Tokens:** Header (`cover`, title, artist) -> Vertical scrolled kinetic lyric lines inside CSS mask (`14%`..`80%`) -> Active line highlighted with glow -> Bottom frosted transport scrubber bar.
- **Flutter Implementation:** `LyricsScreen` over art-tinted `AuroraBackdrop`, `ShaderMask` `0.0 -> 0.14 -> 0.80 -> 1.0` fade mask, `BricolageGrotesque` variable-font kinetic word highlighting with Violet glow shadow, frosted `VoxGlass.surface` playback footer.
- **Status / Gaps:** **Verified with `390x844` React vs Flutter screenshots.** Minor gap: Translation language toggle (`Languages` icon) and Share Lyrics card action sit in backlog v1.1 (`docs/SCOPE_LOG.md`).

| Lyrics (Flutter) | Lyrics (React) |
| --- | --- |
| ![Lyrics Flutter](parity/lyrics_flutter.png) | ![Lyrics React](parity/lyrics_react.png) |

### 3.4 Chats (`7ybCshQ8kceusfCdS6rSDw.frame/index.tsx` -> `lib/features/chats/presentation/chats_screen.dart`)
- **React Layout & Tokens:** Header (`Chats`, QR/Add, Search, Overflow, Avatar) -> Filter pills (`All`, `Unread`, `Favorites`, `Groups`) -> `Archived` row -> Thread list (`PresenceOrb`, Cyan `Live` badge, `EchoTicks`, Aurora unread count) -> Lifted `VoxOrb` above `+ New chat` FAB.
- **Flutter Implementation:** `ChatsScreen` inside `VoxShell` `AuroraBackdrop` with `VoxOrb` dynamically lifted (`bottomClearance: 156`) above `VoxAuroraButton` (`New chat`), Aurora gradient active filter pill, `VoxGlass.readable` thread cards, crew gradient avatar rings, Cyan live dot + read ticks, honest Private copy footer.
- **Status / Gaps:** **Verified with `390x844` React vs Flutter screenshots.** `VibeStatus` horizontal strip & Locked chats lock PIN sit in v1.1 scope per product spec.

| Chats (Flutter) | Chats (React) |
| --- | --- |
| ![Chats Flutter](parity/chats_flutter.png) | ![Chats React](parity/chats_react.png) |

### 3.5 Conversation (`gAsiyN6VGcsrraDH9i85Ld.frame/index.tsx` -> `lib/features/chats/presentation/conversation_screen.dart`)
- **React Layout & Tokens:** Frosted header (`bg-surface/88 backdrop-blur-xl`) -> Wallpaper (`Orbit`, `Plain`, `Dusk`, `Tide`, `Ink`, `Static`) -> Outgoing gradient bubbles + incoming frosted dark bubbles -> `_SongMessageCard` (`Echo` badge, `ContextPortal`, `SingingWave` voice notes, Polls, View-Once) -> Frosted bottom `Composer` + Aurora Send button.
- **Flutter Implementation:** `ConversationScreen` with `_ChatWallpaperLayer` (all 6 presets + interactive wallpaper picker sheet), Aurora gradient sender bubbles (`20px`/`6px` tail corners), `VoxGlass.readable` song cards with `DropLayer` orb drop + `ContextPortal` + `ShareCardExporter` Echo cards, Cyan read ticks.
- **Status / Gaps:** **Verified with `390x844` React vs Flutter screenshots.**

| Conversation (Flutter) | Conversation (React) |
| --- | --- |
| ![Conversation Flutter](parity/conversation_flutter.png) | ![Conversation React](parity/conversation_react.png) |

---

## 4. Remaining v1.0 Screen Parity (`390x844` React vs Flutter)

| Screen / Surface | React Frame Source | Flutter Implementation | Flutter Screenshot | React Reference | Status & Notes |
| --- | --- | --- | --- | --- | --- |
| `VoxShell` & `VoxOrb` | `shared/components/Shell.tsx` | `lib/features/shell/presentation/vox_shell.dart`, `vox_orb.dart` | [home_flutter](parity/home_flutter.png) | [home_react](parity/home_react.png) | **Verified.** Frosted glass bottom bar, glowing Aurora `LIVE` orb, dynamically lifted `VoxOrb` on `Chats`. |
| `Search` | `oS9nDyWFDd1QzYBiBiXNSc.frame/index.tsx` | `lib/features/search/presentation/search_screen.dart` | [search_flutter](parity/search_flutter.png) | [search_react](parity/search_react.png) | **Verified.** Frosted glass search pill, glass recent rows, Aurora-pill browse filters & genre cards. |
| `Sessions` (`LIVE`) | `o8GoKzZwv6nYPdcLDZ2Rbb.frame/index.tsx` | `lib/features/sessions/presentation/sessions_screen.dart` | [sessions_flutter](parity/sessions_flutter.png) | [sessions_react](parity/sessions_react.png) | **Verified.** `PrismGlass` Pass the Aux card, Cyan `Sync Room` card, `Live with your buds` rooms (`Blind Taste` & `Silent Disco` deferred to v1.1). |
| `VoxRoom` | `doS1CdQ5L673qLPtomtkwe.frame/index.tsx` | `lib/features/sessions/presentation/vox_room_screen.dart` | [vox_room_flutter](parity/vox_room_flutter.png) | [vox_room_react](parity/vox_room_react.png) | **Verified.** Host crew-color screen wash takeover, radial Pass the Aux orbit + `AUX` token, Sync Room voted queue, RTDB clock/drift pill & room chat. |
| `Library` | `1ukpDkX4sTC2iiKNrdrDYs.frame/index.tsx` | `lib/features/library/presentation/library_screen.dart` | [library_flutter](parity/library_flutter.png) | [library_react](parity/library_react.png) | **Verified.** Filter pills, `VoxGlass.readable` playlist & collab folder rows, `SonicFingerprintArt` covers. |
| `Playlist` | `ouoND6tLMfpJDsGfLECimf.frame/index.tsx` | `lib/features/library/presentation/playlist_screen.dart` | [playlist_flutter](parity/playlist_flutter.png) | [playlist_react](parity/playlist_react.png) | **Verified.** Cover-tinted `AuroraBackdrop`, frosted control bar, reorderable track list. |
| `Queue` | `gXghLKQ8CjdKDL5iwkzoRP.frame/index.tsx` | `lib/features/player/presentation/queue_screen.dart` | [queue_flutter](parity/queue_flutter.png) | [queue_react](parity/queue_react.png) | **Verified.** Frosted Now Playing deck, drag-reorderable queue, autoplay recommendations. |
| `Onboarding` | `dDpCTM39kqxgqK982MTffG.frame/index.tsx` | `lib/features/onboarding/presentation/onboarding_screen.dart` | [onboarding_flutter](parity/onboarding_flutter.png) | [onboarding_react](parity/onboarding_react.png) | **Verified.** `VoxHeadphoneLogo`, `PrismGlass` intro artwork, 8-char invite code flow, 5-track taste picker & Welcome Session compatibility score. |
| `Contacts` | `3gpvg6sh9XtSJoskLUEha9.frame/index.tsx` | `lib/features/contacts/presentation/contacts_screen.dart` | [contacts_flutter](parity/contacts_flutter.png) | [contacts_react](parity/contacts_react.png) | **Verified.** Segmented contacts/requests/blocked filter pills, salted-hash contact permission card, crew glyph avatars. |
| `AddFriend` | `acbjghUTuiVcZvNtGyk3yT.frame/index.tsx` | `lib/features/contacts/presentation/add_friend_screen.dart` | [add_friend_flutter](parity/add_friend_flutter.png) | [add_friend_react](parity/add_friend_react.png) | **Verified.** Sound Sigil QR + 8-char expiring invite code share card, code redemption, suggested people. |
| `Profile` & `ProfileSheet` | `tcX6jK5DwGip8TAoKxuBD7.frame`, `ProfileSheet.tsx` | `lib/features/profile/presentation/profile_screen.dart`, `profile_sheet.dart` | [profile_flutter](parity/profile_flutter.png) | [profile_react](parity/profile_react.png) | **Verified.** Sonic Fingerprint share export, 6 crew gradient + glyph selector, listening recap stats. |
| `Settings` | `8Woa6DE5zceipEgRtdRnL3.frame/index.tsx` | `lib/features/settings/presentation/settings_screen.dart` | [settings_flutter](parity/settings_flutter.png) | [settings_react](parity/settings_react.png) | **Verified.** Calm Switch (`Full` / `Gentle` / `Still`), appearance & localization, Daily Drop quiet hours, moderation/account deletion entrypoints. |
| `SystemStates` | `3CP9KUdfmqki3fxPEXCac3.frame/index.tsx` | `lib/features/system_states/presentation/system_states_screen.dart` | [system_states_flutter](parity/system_states_flutter.png) | [system_states_react](parity/system_states_react.png) | **Verified.** Offline, error, empty library, and zero-results Midnight Violet Glass recovery cards. |
