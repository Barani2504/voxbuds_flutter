# VoxBuds Privacy, Security & Google Play Data Safety Alignment

## 1. Accuracy of Encryption Claims (No E2EE Misrepresentation)

- VoxBuds does **not** claim "end-to-end encrypted" in UI copy, onboarding, Settings, or Store listings because server-side Cloud Functions, FCM Daily Drop dispatch, moderation reporting, and RTDB live session state operate on server-processed payloads.
- All product copy uses **"Private"** wording and accurately states:
  - **In transit:** TLS 1.3 via HTTPS / Firebase SDK channels.
  - **At rest:** Google-managed Cloud Firestore / Realtime Database encryption at rest.
  - **Disappearing messages:** Automated Firestore native TTL (`expireAt` policy) purges expired messages automatically.
  - **View-once notes:** Best-effort ephemeral UX without guaranteeing OS screenshot immunity.

## 2. Play Data Safety Answers

| Data Type | Collected | Shared | Purpose | Encrypted in transit | Deletion Request |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Email / Phone (Auth) | Yes | No | Account management & security | Yes | Yes (In-app Settings + Web endpoint `deleteAccountWeb`) |
| Profile / Crew Identity & Music Taste Picks | Yes | Yes (Within user circle / live rooms) | Social discovery & compatibility scoring | Yes | Yes |
| Chat Messages, Echoes & Voice Clips (`<= 15s`) | Yes | Yes (Inside circle/chat only) | Core messaging & live listening | Yes | Yes (TTL disappearing + account deletion) |
| Moderation Reports & Blocks | Yes | No (Trust & Safety review only) | Fraud prevention & UGC safety | Yes | Retained only as required for abuse audit |
| Push Token (FCM) | Yes | No | Daily Drop notifications (respects quiet hours/mute) | Yes | Yes (Cleared on sign-out/deletion) |

## 3. Account & Data Deletion Paths

1. **In-app:** `Settings -> Privacy & data -> Delete account` triggers Cloud Function `requestAccountDeletion` (`App Check` + `Auth`).
2. **Web URL (for Play Store listing):** HTTPS Cloud Function `deleteAccountWeb` permanently removes `/users/{uid}`, RTDB user state, and Firebase Auth identity.
