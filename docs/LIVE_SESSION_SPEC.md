# VoxBuds Live Session Engine Specification (Phase 4)

## 1. Backend Selection: Firebase vs Supabase

For VoxBuds v1.0 ("Listen with your people, live and in sync"), **Firebase** (Realtime Database + Cloud Firestore + Cloud Functions + App Check with Play Integrity + FCM + Firebase Emulator Suite) is the stronger choice over Supabase:

| Requirement | Firebase Fit | Supabase Comparison |
| :--- | :--- | :--- |
| **Sub-250 ms playback drift sync** | RTDB exposes `.info/serverTimeOffset` natively so all Android clients estimate `serverNow` against one authoritative clock. | Supabase Realtime Broadcast/Presence does not expose a built-in server clock-offset oracle; requires custom NTP-style roundtrip ping endpoints. |
| **Host drop / clean presence exit** | RTDB `onDisconnect()` guarantees server-side cleanup of crashed/offline participants and triggers atomic `hostUid` migration. | Presence heartbeats rely on Phoenix channel timeouts and require custom Edge/worker orchestration for deterministic host handoff. |
| **Pass the Aux turn timers** | Server `ServerValue.timestamp` + `turnEndsAt` epoch stored directly on `/sessions/{sessionId}/state`. | Requires custom DB triggers / RPC timestamps paired with client polling or manual offset math. |
| **Disappearing messages (TTL)** | Firestore supports declarative native TTL policies (`expireAt`) to delete expired messages automatically with zero cron scripts. | Requires `pg_cron` / scheduled SQL jobs to purge expired rows. |
| **Abuse protection & invite codes** | Firebase App Check (Android Play Integrity) + Callable Cloud Functions natively attest requests before generating/redeeming 8-char invite codes. | App Attestation requires building custom Play Integrity verification middleware on Edge Functions. |
| **3-client & security-rules tests** | Firebase Emulator Suite + `@firebase/rules-unit-testing` runs Firestore + RTDB rules and multi-client state transitions locally in CI. | Requires full Docker/PostgreSQL local stack and custom RLS harness. |

*(Data layer contracts remain isolated behind Dart repository interfaces so v1.1 vector taste similarity could optionally add `pgvector` without touching UI or sync logic.)*

---

## 2. Canonical Host-Authoritative Session Schema (RTDB)

Stored at `/sessions/{sessionId}` in Firebase Realtime Database:

```json
{
  "meta": {
    "id": "sl2",
    "title": "Deep focus hour",
    "mode": "sync_room",
    "hostUid": "f3",
    "musicSourceId": "voxbuds_catalog_v1",
    "chatId": "c8",
    "turnDurationMs": 90000
  },
  "state": {
    "trackId": "s18",
    "positionMs": 42500,
    "playing": true,
    "updatedAtServer": 1764590400000,
    "queue": ["s19", "s22", "s7"],
    "djUid": "f3",
    "turnEndsAt": 1764590490000
  },
  "presence": {
    "me": {
      "uid": "me",
      "name": "Ari Vance",
      "joinedAtServer": 1764590380000,
      "online": true,
      "sourceId": "voxbuds_catalog_v1",
      "driftMs": 12
    }
  },
  "votes": {
    "s19": { "me": true, "f3": true }
  }
}
```

Messages and Echo markers posted inside a room chat or room feed live in Firestore (`/rooms/{sessionId}/messages/{msgId}` and `/chats/{chatId}/messages/{msgId}`), keeping high-frequency clock ticks in RTDB and durable chat history in Firestore.

---

## 3. Sync Math & Drift Correction

Let `serverNowMs = DateTime.now().millisecondsSinceEpoch + serverTimeOffsetMs`, where `serverTimeOffsetMs` comes from RTDB `.info/serverTimeOffset`.

1. **Target Position Calculation:**
   - If `state.playing == true`:
     `elapsedMs = max(0, serverNowMs - state.updatedAtServer)`
     `targetMs = clamp(state.positionMs + elapsedMs, 0, trackDurationMs)`
   - If `state.playing == false`:
     `targetMs = clamp(state.positionMs, 0, trackDurationMs)`
2. **Signed Drift:**
   `driftMs = targetMs - localPositionMs`
   - Positive `driftMs`: client is behind the host -> needs to catch up.
   - Negative `driftMs`: client is ahead of the host -> needs to slow slightly or seek back.
3. **Correction Tiers:**
   - **Hard Seek (`|driftMs| > 250` ms, or `trackId` changed, or play/pause toggled):**
     Seek local `MusicSource` to `Duration(milliseconds: targetMs)` and reset speed to `1.0`.
   - **Soft Nudge (`20` ms `< |driftMs| <= 250` ms):**
     Nudge playback speed proportionally inside `[0.98, 1.02]` (maximum `+/- 2%`):
     - `nudge = clamp(driftMs / 1000.0 * 0.25, -0.02, 0.02)`
     - `targetSpeed = 1.0 + nudge` (e.g., `+200ms` behind -> `1.02x`; `-200ms` ahead -> `0.98x`)
   - **In-Sync Deadband (`|driftMs| <= 20` ms):**
     Set playback speed back to `1.0`.

---

## 4. Pass the Aux & Lifecycle Edge Cases

- **Server-derived Turn Timer:**
  In `pass_the_aux` mode, remaining turn time is always `max(0, state.turnEndsAt - serverNowMs)`. Never rely on local `Timer.periodic` countdown increments without recalculating against `turnEndsAt - serverNowMs`.
- **Turn Expiration & Rotation:**
  When `serverNowMs >= state.turnEndsAt`, the active host (or deterministically selected leader if host just dropped) runs an atomic transaction: picks the next `djUid` from connected `presence` sorted by `joinedAtServer`, promotes the next queued track (or DJ pick), resets `positionMs = 0`, updates `updatedAtServer = serverNowMs`, and sets `turnEndsAt = serverNowMs + turnDurationMs`.
- **Late Joiners:**
  Joining client connects, reads `/sessions/{id}` and `.info/serverTimeOffset`, registers `presence/{uid}` with `onDisconnect().remove()`, immediately computes `targetMs`, seeks to `targetMs`, and starts playing if `state.playing == true`.
- **Host Leaving / Crash (`onDisconnect` Migration):**
  Each participant writes `presence/{uid}` with an `onDisconnect` handler removing the node (or setting `online: false`). When connected clients observe `!presence.containsKey(meta.hostUid)`, clients compute the deterministic successor `nextHostUid = minBy(onlineParticipants, joinedAtServer, tieBreak: uid)`. That client commits an atomic RTDB write updating `meta.hostUid = nextHostUid` (and reassigns `djUid` if the departed host also held the Aux).
- **Reconnect After Packet Delay / Offline Blip:**
  When `connectivity` or RTDB `.info/connected` transitions back to `true`, re-register `onDisconnect()`, refresh `serverTimeOffsetMs`, re-compute `targetMs`, and hard-seek if `|driftMs| > 250ms`.
- **Shared `MusicSource` Guard:**
  All participants must share `meta.musicSourceId`. If a client reports an incompatible source (`clientSourceId != meta.musicSourceId`), local playback pauses cleanly and shows a clear banner (`Switch to shared catalog to sync`).
- **Track-Unavailable Fallback:**
  If `MusicSource.loadTrack` fails or `songId` is unavailable/hidden, client surfaces a non-blocking banner (`Track unavailable — skipping to next queued song`) and, if host, automatically advances `state.trackId` to the next valid song in `state.queue` (or curated fallback track).

---

## 5. Crew Takeover Visual Behavior

Entering `VoxRoomScreen` blends the ambient Aurora orbs and glass ring highlights with `CrewIdentity.forUserId(session.hostUid)` (host crew takeover), while `VoxGlass.readable` enforces a `>= 55%` Bg scrim so text and controls preserve WCAG AA (`>= 4.5:1` / `>= 3.0:1`).
