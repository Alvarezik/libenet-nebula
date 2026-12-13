# LibeNet Nebula — six-donor feature fusion

Date: 2026-12-11. Source basis: six ZIP archives provided by the project owner.
This is **selective, independently written integration**, not a six-way source merge.
The original MAX servers, identities and operating-system permission model remain
external to Nebula. These patches do not certify a working government ID flow.

## Implemented in this pass

| Feature | Entry point | Behavior and caveat |
|---|---|---|
| Local PIN lock | Settings → LibeNet Nebula → Local PIN | Optional 6–12 digit PIN, PBKDF2-HMAC-SHA256 (120,000 rounds), random 128-bit salt; verifier in OS secure storage, startup lock, background re-lock, in-memory cooldown after repeated failures. **Not** full-disk/SQLite encryption, MAX 2FA or root/jailbreak protection. |
| Switcher privacy mask | Settings → Hide screen in app switcher | Enabled by default, paints a non-sensitive Flutter mask on app lifecycle changes. Best effort; a native snapshot may happen before Flutter redraws. Android's separate FLAG_SECURE switch remains available. |
| External link consent | Settings → Confirm external links | Enabled by default, blocks `javascript:`, `data:`, `file:`, non-web schemes and credential-bearing URLs, warns on HTTP, Punycode, raw IP and fake `max.ru` / `gosuslugi.ru` hosts. No URL sent to any cloud scanner. Existing internal MAX link routing remains unchanged. |
| Typing suppression | Settings → Ghost Mode → Send typing | Off by default for chat, post comments and FILE-upload typing events. This does not hide an actual sent message or the network session from MAX. |
| Manual outbox review | Settings → Outgoing queue | Lists current account's pending messages **without message text**; user-initiated resend with duplicate warning. Existing reconnect queue is still automatic. |
| Local connection dashboard | Settings → Connection state | Observes `api.stateStream`, current configured server and whether an app-level proxy is set, without IP discovery, third-party reachability checks or VPN scans. An explicit refresh invokes the existing session wake-up. |
| OS permission review | Settings → Permission review | Reads permission statuses for camera, mic, contacts, location, photos and notifications. Never requests permissions or accesses the underlying data. |
| Protocol regression checks | `scripts/check_protocol_contract.py` | Guards 12 cross-language opcode constants, 10-byte header, packed-size and frame limits. These fixtures are not proof of present-day server compatibility. |

## How each supplied source was used

| Donor | Unique useful idea or existing overlap | Result |
|---|---|---|
| `whitemax-ios-main.zip` (MIT) | iOS-first app shell, user-facing presentation, app switching and message search. Nebula already had search and Flutter/iOS screens. | Added cross-platform app-switcher privacy mask; did not embed Python or copy Swift. |
| `maxim-messenger-master.zip` (no verified root license) | Independent 10-byte MessagePack framing, opcode catalogue, client diagnostics. | Created regression assertions against the current Dart/Rust protocol values; **no source code copied**. |
| `rumax-main.zip` (MIT) | Transport identity and proxy concepts, protocol fixtures, connection diagnostics. | Added local-only connection dashboard and opcode checks. Did not import alternate TLS/WS transport, `telemetry.rs`, or any VPN declaration spoofing. |
| `maxplus-main.zip` (GPL-3.0) | URL safety, privacy controls and encryption UI. Nebula already has a separate encrypted-message module. | Added independent link policy and confirmation UI; no copy of VPN-bypass or alternate encryption claims. |
| `FreeMAX-main.zip` (MIT) | App PIN, local privacy controls, persistent outgoing queue. | Added a PIN screen, manual queue inspector and retry warning. Existing Nebula outbox preserved. Did **not** import FreeMAX's plaintext-fallback file encryption. Ignored unrelated `cs2-cheat/` directory in source ZIP. |
| `avenarius-main.zip` (GPL-3.0) | No automatic address book upload, transparent permission/privacy disclosures, safe mobile defaults. | Added local permission review. Existing opt-in phonebook and privacy controls preserved. No direct Kotlin port. |

## Existing Nebula capabilities kept intact

Chat messages and media, local drafts, chat/message search, folders, stories,
reactions, group chats, polls, bot mini-apps, audio/video call scaffolding,
proxy configuration, multi-account scaffolding, chat encryption module,
anti-read, ghost-mode, view-deleted/history, notification redaction and the
`libenet_pulse` Rust FFI core. Existence in source does **not** independently
confirm a current production MAX server supports every feature.

## Not merged / known gaps

- The six sources are different apps and architectures. Taking **all** functions
  would require extensive adaptation, compatibility and licensing review.
- Live QR login through RuMax WebSocket, native SwiftUI search and other alternate
  protocols are **not** wired into `libenet_pulse` in this pass. Integrating them
  blindly would risk authentication and call breakage.
- Translation bots, all remote-service features, full group-call parity,
  official MAX Digital ID and all future MAX features are not newly implemented.
- PIN does not encrypt `AppDatabase` SQLite; disk-at-rest protection remains
  a separate audit and implementation task.
- App-switcher snapshots on iOS need native integration and device testing
  before claiming dependable preview protection.
- Official documents, Gosuslugi identity verification, NFC identity checks and
  signed QR proofs require a supported authorization path; they cannot be
  fabricated client-side.
- No guarantee against MAX's own server-side visibility, tracking or VPN egress
  IP recognition. No guarantee of future compatibility after protocol changes.

## Validation performed / not performed

Executed in this environment: source structure checks, naming/FFI checks,
previous static privacy and VPN checks, sensitive-storage static checks, new
feature-fusion checks and cross-language opcode guards. The changed Dart source
also underwent delimiter/import review. These are **static** checks.

Not executed here: Flutter/Dart analyzer and unit/widget tests, Rust cargo
build/tests, Android/iOS builds, integration on a live MAX account, push,
WebRTC, VPN/packet-capture and government-service flows. These toolchains and
credentials are unavailable in the current working environment.

After installing a supported toolchain:

```sh
python3 scripts/check_feature_fusion.py
python3 scripts/check_protocol_contract.py
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter build apk --debug --flavor nebula
cargo test --manifest-path native/libenet_pulse/Cargo.toml --all-features
```
