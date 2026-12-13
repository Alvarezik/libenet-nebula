# LibeNet Nebula — integrated engineering checkpoint

Date: 2026-12-11. **This is source code, not a fully validated release.**

## What is actually implemented in this snapshot

1. **Mobile SQLCipher opt-in** (`lib/core/storage/nebula_cipher_database.dart`, `lib/core/storage/app_database.dart`). `sqflite_sqlcipher:3.4.1` provides the Android/iOS database driver; the migration stages an encrypted copy of a legacy SQLite database, checkpoints WAL, preserves `user_version`, compares table row counts, requires integrity / foreign key checks and only then promotes it. Device key stored with `TokenStorage` (OS secure storage). Missing keys fail closed. No fallback from an existing encrypted DB to an empty plaintext database. See `/integration_test/nebula_sqlcipher_device_test.dart`.
2. **P2P WebRTC relay-only toggle** (`NebulaPrivacy.relayOnlyCalls`, `NebulaIcePolicy`). Explicit opt-in; fails the call if there is no TURN endpoint rather than silently using direct ICE candidates. This does **not** make SFU calling or server metadata anonymous.
3. **Media URL guard** (`NebulaMediaUrlPolicy`). Rejects HTTP, URL credentials, literal IP addresses and `.local`/`.localhost`/`.internal` hosts, including on redirects. Not a complete anti-SSRF defense against DNS rebinding.
4. **Nebula Trust Center screen**, displayed in settings, shows local protection controls and states their real limitations. Uses the black/cyan visual palette.
5. **CI device gate** for encrypted SQLite on Android (`android-sqlcipher-device`); adds integration_test for legacy data migration, encrypted header check and lost-key fail-closed behavior.
6. **Static and Python SQLite regression tests** for the wiring, release posture, and WAL checkpoint. Existing previous versions' protocol, account/media isolation, safe download, privacy/VPN, multiclient, and release-signing hardening remain.

## Important constraints

- **No successful Flutter compile, Cargo compile, Android/iOS launch, MAX login or SDK runtime validation** in this environment. A GitHub Actions workflow is configured but has not been run on a pushed copy of this source. Real-device tests required.
- SQLCipher is **experimental and disabled by default** (`LIBENET_ENABLE_SQLCIPHER=false`). It requires on-device migration tests, crash simulation, a restore drill, keychain denial testing and iOS CocoaPods verification before a production rollout.
- Mobile SQLCipher does **not** encrypt Windows, Linux or macOS databases. A separate desktop SQLCipher FFI build is needed, including native ABI verification. Calling all devices fully encrypted would be wrong.
- Legacy plain SQLite pages may remain recoverable in flash wear leveling or historical backups even after deletion. Separate media caching and downloaded external files remain plaintext.
- MAX servers can observe network/session metadata. No client-only patch can prevent server-side collection, or guarantee working on every VPN exit IP.
- No unapproved Gosuslugi / Digital ID credential or document flow was copied into the app. A certificate / App-ID and legally approved Digital ID interface are required to claim those abilities.
- Protocol compatibility is never guaranteed across future MAX server changes. Existing upstream-monitor workflow signals protocol changes; it cannot prove server parity or auto-merge safely.
- `pubspec.lock` cannot be regenerated without Flutter/Dart, so developers must run `flutter pub get` with Flutter 3.44.3 and commit the regenerated lock before cutting a release.

## Mobile test commands

```sh
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter test integration_test/nebula_sqlcipher_device_test.dart \
  -d emulator-5554 --dart-define=LIBENET_ENABLE_SQLCIPHER=true
cargo test --manifest-path native/libenet_pulse/Cargo.toml --all-features
cargo check --manifest-path native/libenet_bridge/rust/Cargo.toml
flutter build apk --debug --flavor nebula
```

Run `python3 scripts/check_integrated_release.py` first. The device test intentionally uses a separate `nebula_ci_cipher_fixture.db` and must run on a disposable emulator, not a real user's library.

## Gate matrix

| Area | Source code | Statics run here | Runtime / acceptance |
|---|---|---|---|
| Branding / UI | Implemented | PASS | Widget/device test required |
| App security controls | Implemented | PASS | Network capture and Android/iOS tests required |
| VPN safe route | Existing changes preserved | PASS | VPN lockdown and WebRTC IP-leak tests required |
| TURN relay-only P2P | Implemented, opt-in | PASS | Calls with & without TURN on 2 networks |
| Messaging / media / notifications | Previous source behavior preserved | Source-level regressions PASS | MAX live account testing required |
| Multi-account isolation | Previous source behavior preserved | SQLite/source tests PASS | Switch during async downloads on device |
| SQLite encryption mobile | Implemented, opt-in | Static PASS | SQLCipher emulator tests NOT RUN |
| SQLite encryption desktop | Not implemented | N/A | Need native SQLCipher ABI / key store |
| MAX newest functions | Limited to existing protocol handlers | Opcode contract PASS | Protocol/device testing required |
| Digital ID / Gosuslugi | Official handoff only | Source review | Approval and service-specific integration needed |
| Release artifact | CI configured | YAML/Bash checked | No verified APK in this environment |
