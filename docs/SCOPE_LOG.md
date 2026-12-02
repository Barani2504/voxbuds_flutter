# VoxBuds Scope Log

Tracks every scope cut, deferral to v1.1, and design/behavior deviation from the React prototype.

## Deferred to v1.1 Backlog (Do Not Build Until v1.0 Closed Testing)

| Item | React Source | Reason / Notes |
| --- | --- | --- |
| **Blind Taste** session mode | `src/shared/chatData.ts` (`sessionModes`), `src/o8GoKzZwv6nYPdcLDZ2Rbb.frame` | Does not serve v1.0 hero focus (Pass the Aux & Sync Room). |
| **Silent Disco** session mode | `src/shared/chatData.ts` (`sessionModes`), `src/o8GoKzZwv6nYPdcLDZ2Rbb.frame` | Deferred to v1.1 dual-channel room work. |
| **Vibe Status** ring & viewer/composer | `src/dcYiow1yT3R7ghSKdgtjSc.frame`, `src/7ybCshQ8kceusfCdS6rSDw.frame` | Removed from v1.0 `Chats` header row; replaced in hero priority by Daily Drop. |
| **Full Group Info** | `src/cpjMVc4eAx8BjHtykXizgR.frame` | Minimal member/leave controls stay accessible from `Conversation`; full media/playlist tabs deferred to v1.1. |
| **Community** | `src/vwrPz1wsbF84Fy35Ee3RVr.frame` | 5-line placeholder stub in React prototype (`data-mp-placeholder`); design and build in v1.1. |
| **Chat Media** | `src/j1RVsKh3ECkk85WSRipnWm.frame` | 5-line placeholder stub in React prototype (`data-mp-placeholder`); design and build in v1.1. |
| **Friend Profile + Taste Bridge** | `src/crTkcZ47HQhCHYGF2eSfT9.frame` | Compatibility score appears in v1.0 Onboarding Welcome Session; full profile & Taste Bridge deferred to v1.1. |
| **Explore** (Bridge Builder, Discovery Dial, Human-made filter) | `src/mGYhpAzpwTvz1KXyn6Bv17.frame` | Tab 2 in v1.0 is `Search` (not `Explore`). |
| **Sonic Map** | `src/fQG3VVRiu1xjVCc9VmDkTw.frame` | Constellation view and Home teaser deferred to v1.1. |
| **Create Playlist & Share Playlist** | `src/saMBdA5NSYyc4sVneuvixH.frame`, `src/uVC3m5G5Ldo86dUN3ZtP1J.frame` | Full collaborative playlist creation/permissions flow deferred to v1.1 (v1.0 focuses on playback + library browsing). |
| **Downloads** | `src/r9f5FYvUM1Ps5VZbgGY2jr.frame` | Offline track download manager deferred to v1.1. |
| **Podcasts** | `src/152XXEUA7zUd7Ckcsh8NkB.frame` | Podcast directory & episode player deferred to v1.1. |
| **Artist** | `src/6Ckbfo5R22Q3tqpsurEi2N.frame` | Dedicated artist page deferred to v1.1. |
| **Third Language (`gen_l10n`)** | — | **User override (Phase 0):** User requested linking world languages + Indian languages in v1.0 (`en` base + world & Indian locales via `flutter_localizations` + `gen_l10n` ARB files). |

## Music Source & Licensing Audit

- **BitChord (`https://github.com/kushagrasinghx/BitChord.git`)**: Audited in Phase 0. BitChord is **GPLv3** and acts as an unofficial **YouTube Music (InnerTube)**, **JioSaavn**, and **Spotify** client with pluggable module sources. It is **not** compatible with Google Play IP/copyright policy or VoxBuds' strict requirements (*"Use royalty-free or CC tracks ... or bundled samples. NEVER use or imply Spotify content. Keep a docs/MUSIC_RIGHTS.md listing the legal source of every track"*). Therefore, BitChord's audio providers and GPLv3 code are NOT imported; Phase 2 will implement VoxBuds' own `MusicSource` interface backed by legal CC0/CC-BY samples and/or verified royalty-free APIs (e.g., Audius/Jamendo after verifying API terms) documented in `docs/MUSIC_RIGHTS.md`.

## Design & Technical Deviations from React Prototype

| Area | React Prototype | v1.0 Flutter App |
| --- | --- | --- |
| **Visual Language** | Dark violet/magenta/cyan gradients, `MeshBackground` blur blobs, `glass` backdrop blurs, `PrismGlass`. | **Midnight Violet Glass** (Dark hero default `#0B0B12` + frosted `VoxGlass` + drifting 3-orb `AuroraBackdrop` + `PrismGlass` tilt specular) and **Lavender Mist** Light (`#F4F1FF`, `#6D28D9`), 6 crew gradient pairs with glyphs/initials, zero drop-shadows on flat lists replaced by soft colored violet/magenta glows. |
| **Navigation Tabs** | `Home \| Explore \| Chats \| Library \| Sessions` | `Home \| Search \| LIVE (center, glowing Aurora orb) \| Chats \| Library`. |
| **Typography** | Runtime Google Fonts (`Outfit`, `Inter`, `Roboto Flex`), tracked all-caps eyebrows, middle-dot meta strings. | Bundled OFL TTFs (`Bricolage Grotesque`, `Instrument Sans`), larger tight-tracked weights (700-800), sentence case everywhere, comma/multi-line metadata, no arrows on buttons/links. |
| **Privacy & Encryption Copy** | Claims "Your personal messages are end-to-end encrypted" (`Chats`, `Conversation`). | Removed E2EE claim; uses accurate "Private" wording describing TLS in transit + encryption at rest. |
| **Invite Codes** | 6-char mock code (`VX7K2Q`), client-only redeem. | 8-char unambiguous alphabet, expiring, rate-limited via Cloud Function + App Check; onboarding code redeem launches Welcome Session. |
| **Motion Architecture** | `MeshBackground`, `PrismGlass`, `stagger()` entrance on all lists, `vmDemo` inside main app. | Restored `PrismGlass` (mobile `sensors_plus` accelerometer tilt + chromatic dispersion border, disabled outside `CalmLevel.full`) and `AuroraBackdrop`, `BeatClock` Orb pulse (`<=2%`), `PressSquish`, `RingBurst`, `ContextPortal`, `DropLayer`. `FrameBudgetMonitor` auto-drops `Full` -> `Gentle` if >10% janky frames over 5s. `vmDemo` moved to `packages/vox_motion/example`. |
| **Hero Additions** | Prototyped partially (1:14 static Echo pin, no Daily Drop, no share image export, no home widget). | Full **Echoes** (voice <=15s / emoji / text <=80 chars on waveform & chat), **Daily Drop** (random daily window, 2-min post window, streak + weekly recap), `RepaintBoundary.toImage` share cards, single-size Android `home_widget` (`VoxHomeWidgetProvider`). |
| **Backend & Live Sync** | Mock client-only React state without backend persistence. | Firebase backend selected over Supabase (`docs/LIVE_SESSION_SPEC.md`): RTDB host-authoritative state + `.info/serverTimeOffset` + `onDisconnect()` migration + Firestore rules/TTL + Cloud Functions v2 (`firebase/`). Offline/emulator-free Flutter builds run deterministically behind `SessionRepository` / `InMemorySessionBus`. |
