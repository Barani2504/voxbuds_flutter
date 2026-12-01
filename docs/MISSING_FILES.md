# Missing Files, Assets & External Configs Audit (Phase 0)

Every item below was identified during the Phase 0 audit as missing from the repository and required before the corresponding phase can ship.

## 1. Bundled Typography (Resolved in Phase 1)
- Bundled in `assets/fonts/`:
  - `BricolageGrotesque-Variable.ttf` + `BricolageGrotesque-OFL.txt`
  - `InstrumentSans-Variable.ttf`, `InstrumentSans-Italic-Variable.ttf` + `InstrumentSans-OFL.txt`

## 2. Legal Audio Source & Track Assets (Needed for Phase 2)
- Verified royalty-free / Creative Commons audio tracks (bundled CC0/CC-BY samples in `assets/audio/` or verified Jamendo / Audius API integration + credentials).
- Waveform peak data / LRC timed lyric files matching real audio durations.
- *Audit note:* User-suggested reference repo `https://github.com/kushagrasinghx/BitChord.git` is GPLv3 and uses unofficial YouTube Music (InnerTube) + JioSaavn + Spotify integration, which violates Google Play IP policy and the VoxBuds non-Spotify rule. It cannot be used as `MusicSource`.

## 3. Firebase Backend & Configs (Needed for Phase 3 & Phase 4)
- `android/app/src/dev/google-services.json`
- `android/app/src/staging/google-services.json`
- `android/app/src/prod/google-services.json`
- `lib/firebase_options.dart` (generated via `flutterfire configure`)
- `firebase.json`, `firestore.rules`, `database.rules.json`, `storage.rules`
- `functions/` (Cloud Functions for 8-char unambiguous expiring rate-limited invite codes + App Check enforcement, Daily Drop scheduler, TTL cleanup)

## 4. Google Play Console & Release Assets (Needed for Phase 3 Internal Track -> Phase 7)
- Google Play Console developer account (Personal vs. Organization decision — **create now**) + Internal Testing Track configured
- Release upload keystore (`android/upload-keystore.jks` + `android/key.properties`, gitignored)
- Hosted Privacy Policy URL (`https://...`)
- Hosted Web Account Deletion URL (`https://...`, required by Google Play alongside in-app deletion)
- Play Store listing graphics (feature graphic, adaptive icon foreground/background assets, screenshots)

## 5. Prototype Stubs Confirmed (Deferred to v1.1)
- `vox_motion_code_report.md` was referenced in the brief and not attached as a separate file, **but** all 30 React `.frame/index.tsx` files, `vmDemo.frame`, the router (`src/iyU88ma32hEYGqiqEytQVy.prototype/index.tsx`), `src/shared/`, and `index.css` are present verbatim in the parent workspace.
- `ChatMedia` (`j1RVsKh3ECkk85WSRipnWm.frame`) and `Community` (`vwrPz1wsbF84Fy35Ee3RVr.frame`) are 5-line stubs in the React source (intentionally deferred to v1.1).
