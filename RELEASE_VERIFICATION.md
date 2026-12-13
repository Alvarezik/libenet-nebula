# LibeNet Nebula — consolidated source candidate

Date: 2026-12-11

**Status: SOURCE ONLY. NOT A VERIFIED RELEASE APK.**

## Completed in source

- Consistent LibeNet Nebula branding, `libenet_pulse`, `libenet_bridge` local core.
- Private-by-default controls: redacted notifications, contact opt-in,
  VPN-bound routing (no client VPN scanning/bypass), restrictive link previews,
  optional screenshot protection and PIN.
- Account-scoped contacts, download metadata, media caches and decrypted
  memory caches; account data purge and crash-safe contacts schema migration.
- Protected per-account recent-download metadata; no plaintext fallback.
- HTTPS-only media download with bounded redirects and transfer limits.
- Native SQLite factory on mobile, FFI factory on desktop.
- iOS and Android backup protections and iOS app-switcher shield.
- CI for Flutter analyzer, tests, Rust checks and Android debug build,
  plus protocol/account/privacy regression suites.
- Source archive rlottie bootstrap pinned to original Komet git submodule SHA.
- Release signing fails if a custom Android keystore is not configured.

## Checks executed here

PASS: scripts/check_rebrand.py
PASS: scripts/check_protocol_contract.py
PASS: scripts/security_audit.py
PASS: scripts/check_vpn_privacy.py
PASS: scripts/check_sensitive_storage.py
PASS: scripts/check_feature_fusion.py
PASS: scripts/check_privacy_backups.py
PASS: scripts/check_account_purge.py
PASS: scripts/check_contacts_migration.py
PASS: scripts/check_dart_source_shape.py
PASS: scripts/check_release_readiness.py
PASS: Swift syntax-only parse, AppDelegate
PASS: XML, Cargo TOML and key YAML parsing
PASS: Bash syntax-only parse, native bootstrap/build scripts

## Integrated source changes (not yet device verified)

- Added optional Android/iOS SQLCipher staging, device-key storage and fail-closed
  checks; `sqflite_sqlcipher` and platform CI test added. **Do not enable by
  default until successful Android/iOS migration runs.**
- Added P2P TURN-only WebRTC toggle, URL host safeguards, Trust Center screen.
- Added Python source contract and Android emulator workflow. These workflows
  are authored, not yet executed on GitHub Actions.
- Desktop SQLite still plaintext. `pubspec.lock` needs regeneration by Flutter.

## Not yet complete or verifiable

NOT RUN: Flutter analyzer, Dart/Flutter tests, Rust compilation/tests, APK
build, real device startup, MAX login/messages/calls, network traffic capture,
VPN lockdown and WebRTC IP-leak tests. Flutter/Rust and Android build chain
are unavailable in the execution environment.

NOT IMPLEMENTED: SQLCipher encryption of existing primary SQLite DB, full
live-server feature parity with current MAX, certified digital documents and
Gosuslugi integration. Using MAX servers cannot make users anonymous to MAX.
No APK is included in this archive.

## Reproduction

Run `bash scripts/build_android_verified.sh` on a machine with Flutter 3.44.3,
JDK 17, Android SDK/NDK, Rust stable with Android targets and Git access;
then complete `docs/QA_MATRIX.md` on a test account. Release gates:
`docs/RELEASE_GATES.md`.

## Nebula Lab source checkpoint

See `docs/DEVELOPER_LAB.md`. Run `python3 scripts/check_developer_suite.py`, `flutter analyze` and `flutter test`, then Android emulator integration tests. A passing static check does not establish client runtime correctness, background persistence, server logs, or encryption.
