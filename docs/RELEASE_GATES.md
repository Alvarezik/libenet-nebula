# LibeNet Nebula — release gates (source candidate)

**Status: SOURCE CANDIDATE. NOT RELEASED / NOT DEVICE-VERIFIED.**

Do not label an APK as privacy-audited or stable merely because Python/static
checks pass. These are engineering gates, not marketing checkboxes.

| Gate | Command / evidence | Current result |
|---|---|---|
| Identity / Flutter-Rust paths | `python3 scripts/check_rebrand.py` | PASS (static) |
| Protocol contract | `python3 scripts/check_protocol_contract.py` | PASS (static fixtures) |
| Existing privacy and VPN invariants | `python3 scripts/security_audit.py`, `python3 scripts/check_vpn_privacy.py` | PASS (static) |
| Local data retention / account isolation | `python3 scripts/check_account_purge.py`, `python3 scripts/check_contacts_migration.py` | PASS (Python SQLite harness) |
| New media, download metadata and crypto cache guards | `python3 scripts/check_release_readiness.py` | PASS (static) |
| Flutter/Dart static analyzer | `flutter analyze` | NOT RUN (Flutter SDK unavailable here) |
| Flutter widget and unit tests | `flutter test` | NOT RUN (Flutter SDK unavailable here) |
| Rust tests, FFI compile | `cargo test ...`, `cargo check ...` | NOT RUN (Rust toolchain unavailable here) |
| Android debug build | `bash scripts/build_android_verified.sh` | NOT RUN (Flutter/NDK unavailable here) |
| Signed production APK | `flutter build apk --release --flavor nebula` after setting Android keystore | NOT RUN (requires private signing key) |
| Messages / calls / notifications | `docs/QA_MATRIX.md` on a test account | NOT VERIFIED |
| VPN-only route and WebRTC IP leakage | Android lockdown VPN + packet capture | NOT VERIFIED |
| Digital ID / documents | Official service / approved integration | NOT AVAILABLE inside the custom client |
| Local SQLite database encryption | Platform SQLCipher migration with rollback tests | NOT IMPLEMENTED |
| Third-party behavior / server tracking | Device traffic capture and backend knowledge | NOT VERIFIED / cannot control MAX backend |

## Additional integrated gates (2026-12-11)

- Run `python3 scripts/check_integrated_release.py` (source contract only).
- Run CI job `android-sqlcipher-device` and inspect actual encrypted file header,
  preserved row counts, lost-key failure and on-device FFI errors.
- Do not enable SQLCipher for production until tests are green on BOTH Android
  and iOS, including interrupted migration and old WAL journals.
- Check new Trust Center and TURN relay-only behavior on device; verify that
  a relay-only call fails cleanly when no TURN server is provided.
- Regenerate `pubspec.lock` with Flutter 3.44.3 before signing any release.
- Desktop local SQLite remains unencrypted. This is a release caveat, not a
  completed privacy gate.

## Why a green Python run is not enough

Python checks inspect source invariants and test SQLite SQL using Python's
sqlite3 driver. They do not execute the Flutter sqflite plugin, native FFI,
Android notifications, real WebRTC ICE, or MAX server protocol.

## Build and verification workflow

1. Import source into a proper Git repository, including `LICENSE` and
   `ATTRIBUTION.md`; keep third-party notices.
2. Install Flutter 3.44.3, JDK 17, Android SDK/NDK, Rust stable with Android
   targets; CI defines the pinned toolchain.
3. Run `bash scripts/build_android_verified.sh`. This fetches pinned rlottie,
   runs static checks, Flutter analyzer, Flutter tests, Rust checks and builds
   a debug APK. Fix all failures; do not mark as passed until job is green.
4. Install the debug APK on a clean test Android and complete `QA_MATRIX.md`
   with a secondary MAX account and known test contacts.
5. For release builds, create an independent signing key. Add
   `android/key.properties` locally; **never commit the file or keystore**.
   `build.gradle.kts` aborts release tasks if signing is absent.
6. Use a CI/release account and repository under your own control for update
   checks (`LIBENET_RELEASE_OWNER` / `LIBENET_RELEASE_REPO`).
7. Release only if no P0 failures remain, security tests are independently
   reproduced, and the release APK is signed and traceable to a commit.

No arbitrary MAX server response can be promised to remain compatible with an
unofficial protocol implementation. MAX Open Client API access, where granted,
is a separate process and does not include Digital ID automatically.
