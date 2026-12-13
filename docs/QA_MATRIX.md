# Manual end-to-end QA — LibeNet Nebula

Run twice: with VPN disabled and with Android **Always-on VPN** plus
**Block connections without VPN**. Use only a test account and synthetic
messages/documents. Record a redacted PASS/FAIL for each scenario.

## P0: must pass before any public release

1. Fresh install; onboarding without crash; no nonessential phonebook or
   location permissions before user action.
2. SMS login, wrong code, 2FA, token refresh; reconnect after Wi-Fi/mobile
   handover; clear error when account is denied by server.
3. Send/receive private and group messages, edit, delete, reply, forward,
   reactions; verify unread counters and drafts after process restart.
4. Send/download photos, voice, videos, documents, stickers; large media
   within limits; interrupted download and resume; redirect is HTTPS-only.
5. Two accounts with identical local media name and message ID:
   **neither files nor preview/notifier state should cross accounts**.
6. Start download or decrypt request in account A, switch to B before it
   completes; make sure B sees none of A's decrypted content or metadata.
7. Delete A locally: A's draft, token, history, media files, keys and cache
   gone; B remains intact. No claim about server-side deletion.
8. Privacy notifications: message text/sender hidden even when app is killed
   or before Flutter settings have loaded; permission revocation respected.
9. PIN lock, screenshot protection, app switcher shield and reset behavior.
10. Open a regular HTTPS link, an HTTP link, a Unicode/Punycode domain, a
    redirect and an intentional `max.ru` deep link; no silent credential leak.
11. VPN lockdown active: chat, media, app update check, DNS and reconnect do
    not create direct traffic when tunnel drops. Verify packet capture.
12. WebRTC voice/video calls with VPN and without: inspect ICE candidates,
    selected route and STUN/TURN traffic; no unprotected direct IP leak.
13. Android app signing + identity (`app.libenet.nebula`): install, upgrade,
    app-data continuity, rollback handling, uninstall/reinstall with backups.
14. Exercise an intentionally failing secure store: sensitive history must
    remain in memory, never be saved to SharedPreferences in plaintext.

## P1: feature coverage

- Chats, channels, groups, folders, pinned and archived chats, story feed.
- Calls, video calls, call interruptions, route changes, speaker/mic selection.
- Saved messages, encrypted messages and image round-trips (real FFI build).
- Settings/theme accessibility, Russian/English locale, large fonts,
  landscape, keyboard overlay, dark theme and external share intents.
- Push paths: foreground, background, cold start; FKM; FCM only if separately
  enabled with valid own Firebase credentials and consent.
- iOS/macOS/Linux/Windows packaging: smoke tests on each supported target.

## Government features

Digital ID, biometric enrolment, NFC document emulation and signing require
properly authorized official implementations. Nebula should send users to
valid official services, not fabricate validated documents/QR codes. The
separate Digital ID integration is not certified in this source candidate.

## Evidence record

Keep build SHA, OS/build numbers, runtime error, timestamp and redacted steps.
Never collect SMS codes, access tokens, secret key material or real identity
screenshots in diagnostic logs. A real network capture is required to substantiate
any "no app-origin telemetry" statement; server-side data retention remains
outside the client's control.

## Deleted-archive integrity regression (source pass 2026-12-12)

- With archive off, single `REMOVED` and bulk `notifMsgDelete` must remove
  locally cached messages even if only the FKM listener handles the event.
- With archive on, duplicate FKM/main-chat deletion must not generate duplicate
  archived attachments, reset the deletion timestamp or alter other accounts.
- Stop the process during a media copy; restart and verify no partial archive
  file appears under a final media filename. Repeat with an older truncated file.
- Import a test archive containing 50,600 deleted rows; confirm retention
  threshold/max entries, including records with NULL `deleted_at`, can be
  enforced without losing a second account's data or active chat messages.
- Simulate interrupted SQL/file removal; verify old unused vault media are
  eventually cleaned after the grace period and active archived media survive.
- Re-sync server history with different sender/chat/time metadata for an
  already deleted message; original locally saved fields must not change.
