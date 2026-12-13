# LibeNet Nebula validation record

## Static checks

- Flutter package name (`libenet_nebula`) is unique from the transport Dart plugin (`libenet_bridge`).
- Core Rust package (`libenet_pulse`) is referenced via a local `path` dependency, not a remote Git tag.
- Crypto FFI library (`libenet_crypto`) and its Dart dependency share the same stem.
- Generated Rust-bridge Dart and Rust content hash constants are unchanged and pairwise equal after mechanical renaming.
- Android namespace, `applicationId`, `MainActivity` source path and native method channel prefixes agree.
- The original Firebase credentials are **not** included in the fork. FCM can be enabled only by explicit `LIBENET_ENABLE_FCM=true` after configuring independent Firebase and Gradle credentials.
- Auto-updates cannot query upstream releases without an explicit `--dart-define` repository owner and name.
- No unowned HTTPS host is claimed for native deep links or iOS Web Push.
- App boot no longer waits for a package-info lookup just to detect an obsolete upstream flavor.
- All temporary launcher icons derive from the provided LibeNet Nebula graphic; replace with the dedicated icon design later.

- Package/display identities now use **LibeNet Nebula**, the transport Rust package is **libenet_pulse**, and FFI Dart/Rust uses **libenet_bridge**.
- This source ZIP does not include the externally hosted `rlottie` Git submodule; desktop build environments must fetch it separately.

## Not executed in this environment

- `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk` — Flutter SDK unavailable.
- `cargo test`, `cargo check` — Rust toolchain unavailable.
- Login against live MAX services, push delivery, voice calls, video calls, APK launch and signing — not verified.

## Reproduction

Run `python3 scripts/check_rebrand.py` for static invariants, then the commands in `README.md` on a machine with Flutter and Rust. A GitHub Actions `Verify LibeNet Nebula` workflow has the same jobs to expose remaining compiler, test and packaging issues.

## Privacy and compatibility hardening source checks

- `python3 scripts/security_audit.py` verifies a static policy subset. It is
  not a runtime packet trace, decompilation audit, or privacy certification.
- `python3 scripts/check_rebrand.py` verifies app names, local Rust dependency
  references, platform identifiers and FFI naming.
- `test/privacy_auth_link_policy_test.dart` exercises URL lookalike attacks,
  official callback allowlists and trace defaults. Flutter tests NOT executed
  in the editing environment, because Flutter is unavailable.
- `scripts/check_upstream.py` compares public GitHub `main` branch heads to
  dated observed SHA baselines; requires network. It does not know the
  commit identity of vendored user archive, and does not auto-merge.
- Full Android build, Rust tests, security scans and live network tests must
  be run on a developer build machine / GitHub Actions.

## Additional source checks (Privacy Center v2)

The updated `scripts/security_audit.py` checks **30** source-level invariants, including fail-closed native notification defaults, Flutter startup ordering, local FKM and native FCM redaction, screen protection, contact opt-in and removed VPN bypass and default third-party DoH fallback. `test/nebula_privacy_preferences_test.dart` adds fresh-installation and preference persistence tests, but those tests have not been executed without Flutter.

A successful static check is not proof of compilation, security, privacy of server traffic or functioning MAX login. Review `docs/PRIVACY_CENTER.md` and perform the hardware QA there before publishing an APK.

## VPN privacy source changes

Run `python3 scripts/check_vpn_privacy.py` and review `docs/VPN_PRIVACY.md`. These checks reject VPN detection, Android process binding to a non-VPN route, and default automatic external DoH fallback. **On-device packet captures and VPN-on functional testing are still necessary.**
