# LibeNet Nebula — source comparison, 11 December 2026

## Scope and provenance

This review uses the six archives supplied by the project owner and the existing `LibeNet-Nebula-VPN-Privacy` source tree. The GitHub collection `RuslanStrogov/awesome-max-integrations` is a directory of projects, not a verification of source availability, license compliance or privacy. No third-party binary was executed, no accounts were used, and no upstream dependency was automatically merged.

**Correction:** As reviewed via GitHub's public directory endpoint on 2026-12-11, `Team-YeMax/YeMax` exposes only `README.md` and `LICENSE` in its repository root. A reproducible source implementation is not available in this public tree. Do not label YeMax open source merely because its landing page has a GitHub link.

## Reviewed uploads

| Archive | Source status and license | Useful evidence | Decision |
| --- | --- | --- | --- |
| `whitemax-ios-main.zip` | SwiftUI app source, MIT license. Bundles large Python runtime; `pymax` Git submodule not included in standalone ZIP. | iOS app shell; auth and UI patterns. README explicitly says proof-of-concept, not recommended for a stable production client. | Study only; do not vendor its Python runtime. |
| `maxim-messenger-master.zip` | Flutter/Dart app source; **no top-level license file found**. | Independent MessagePack/protocol parser, reconnect policy, CLI and tests. | Study architecture; do not copy code until license is clarified. |
| `rumax-main.zip` | Rust source, MIT. | Dual transport (mobile TLS and web WebSocket), protocol structs, auth and media. | Compare protocol behaviors, but do NOT port `src/api/telemetry.rs`: it sends synthetic NAV/PERF activity and `vpn: 0` metadata. |
| `maxplus-main.zip` | Rust/Tauri/Svelte source, GPL-3.0. | Rich UI, proxy controls, encryption settings, calling components. | Selective study. `src-tauri/src/vpn_bypass.rs` explicitly exposes VPN checks and physical network routing; do not import it into Nebula. Independently review any custom E2E claims and transport security before reuse. |
| `FreeMAX-main.zip` | Native Kotlin/Android source, MIT. | Account-scoped persistent message outbox and Android Keystore-based encrypted local files. | Architectural reference only. `CryptoStore.writeAtomic()` falls back to plaintext when encrypt() returns null, so **do not port it verbatim** into a privacy-first client. ZIP also contains an unrelated `cs2-cheat/` tree; exclude all unrelated code. |
| `avenarius-main.zip` | Kotlin Multiplatform/Compose source, GPL-3.0. | Privacy disclosure, minimal permission strategy, call-state parsing and platform tests. | Useful for test-case and architecture comparisons. Its README says Gosuslugi integration and group calls are not implemented. |

### Observed duplicates

`LibeNet Nebula` already has a queued-message implementation at `lib/backend/modules/outbox.dart`, so the FreeMAX outbox is **not copied**. Nebula already has multi-account logic, calling surfaces, privacy settings, and a Rust-based MAX protocol client; merging entire other clients would create redundant session handling and increase data-exposure risks.

## Applied changes in this Nebula source tree

1. **Drafts now opt in to secure persistence**: `DraftStore` uses `PerChatJsonStore(secure: true)` with the existing `TokenStorage` secure storage adapter. The `chat_drafts` SharedPreferences entry is migrated and deleted. The new secure key is `nebula_secure_store_chat_drafts`.
2. **Fail closed for draft persistence**: when secure storage is unavailable, drafts are kept in memory instead of being written to a plaintext fallback. `securePersistenceAvailable` is visible in Nebula's privacy settings. Note that in-memory edits may be lost on app restart when the secure store is unavailable.
3. **Contact presentation cache is session-only**: `ContactCache.load()` wipes old `contact_cache_v1` SharedPreferences data; names, avatar URLs and flags are no longer written to preferences. This may briefly delay name availability on cold start until other caches or server data supply it.
4. Added `test/nebula_sensitive_cache_test.dart` and `scripts/check_sensitive_storage.py` for regression checks.

These are independent LibeNet modifications inspired by privacy risks observed in the donor source trees; no source code or binaries have been copied from those projects.

## Important unresolved risks

- `AppDatabase` is a separate SQLite store whose content is **not established to be encrypted**. The changes above do not make all locally cached messages and profiles secure at rest.
- Secure draft storage depends on availability of platform secure-storage facilities; mobile and desktop behavior must be verified on each supported OS.
- Server-side MAX metadata, identity and messages are not hidden by these local changes. No government document or MAX Digital ID feature was enabled or validated.
- The protocol may change. No future MAX upgrade compatibility guarantee is possible without ongoing test builds and live integration checks.
- Source code review is not malware-free certification. No dynamic instrumentation, APK install, traffic inspection or third-party binary execution was performed.

## Verification record

- **Observed**: six ZIPs opened, source and licenses inspected, code examples checked; GitHub repository directory for YeMax inspected.
- **Passed**: the existing Nebula rebrand check, existing static privacy audit, VPN privacy audit, and the new sensitive-storage static check.
- **Not executed**: `flutter pub get`, `flutter analyze`, `flutter test`, native Rust `cargo test`, Android build, actual MAX login, calls, government flows, or VPN network tests. Flutter/Dart/Rust build toolchains are absent in this environment.

## Priority follow-up before production

Use a complete platform build/test pipeline. Audit `AppDatabase` and message/media cache encryption before claiming device-at-rest secrecy. Run network capture on a test account under VPN lock-down. Integrate future functionality only with isolated protocol fixtures and regression tests. Validate official Digital ID permissions separately from general messaging.
