## Theme Studio v0.2.1+6 — 2026-12-12

- Integrated eight local presets (Nebula, Liquid Glass, AMOLED, Arctic, Aurora, Solar, Graphite, Rose), 14 editable color slots, independent geometry, opacity, blur, glow, gradient and motion controls.
- Added a themed preview for the messenger, full-screen theme editor with HSV/HEX picker, contrast warnings, saved local theme library (max 24), validated JSON clipboard import/export, and links to existing fonts/wallpapers settings.
- Connected tokens to Material 3 app-wide colors/cards/app bars/inputs, real conversation bubbles (including independent text colors), composer, navigation pills, and new Nebula panels. Preserved existing chat grouping radii and privacy features.
- Used the bundled Liquid Glass shader only on supported graphics backends; otherwise falls back to frosted `BackdropFilter`. Respect reduced effects/motion and keep glass opt-in.
- Kept legacy Appearance/Accent configuration untouched until the user explicitly activates a Studio profile; theme data stays on-device and contains no account information.
- Added Flutter model and widget tests, Python structural regression tests and a CI verification step.
- **Limits:** no Flutter/Rust SDK or mobile device available for compilation/performance tests. Bespoke legacy screens not yet fully tokenized.

## Deleted Message UX & archive hardening (2026-12-11)

- Added ghost/frosted, muted, and compact deleted-message bubbles in dialogs and group chats. Adjustable 45–100% opacity, local timestamp/badge, and independent inline display toggle.
- Added a private per-sender/per-chat archive explorer, combined filters, literal-text search, pagination, local media previews, and scoped local erase confirmation.
- Prevented deleted media from refetching over the network while rendering archived messages.
- Replaced `INSERT OR REPLACE` on messages with an archive-preserving UPDATE + INSERT OR IGNORE, preventing lost deletion state and media after history refresh.
- Synchronized deletion events with database snapshots, blocked accidental server actions on archived bubbles, and updated comparisons to include archived-media metadata.
- Added widget tests, Python SQLite regression tests and CI integration. Compilation/device results remain UNKNOWN.

## Nebula Lab: developer diagnostics, background, deleted archive (2026-12-11)

- Hidden `Powered by LibeNet` 7-tap entry, in-app three-tab developer center, filtered/redacted local logs and copy, optional 24h Android background event ring.
- Added permission/battery status checks and manual permission status snapshot (no access to system-wide logs or remote MAX server logs).
- Added opt-in deleted-message cache retention: SQLite v25, age/count policy, active-account isolation, optional cached-file preservation, one-click local erase, duplicate FKM/client event protection.
- User-confirmed Android app termination now attempts disabling FKM, disconnects socket, stops known foreground services, finishes task and kills process. OS restart remains possible.
- Preserved network routing and security defaults. No fake server identity, forgery of government documents or authentication, unapproved API access, or stealth service.
- Added source-level checks and CI line for developer suite. Full Flutter/Android/iOS builds still **UNKNOWN**, not verified.

## Source candidate: consolidated privacy and release-hardening pass

- Protected multiple accounts from cross-profile media and encrypted-preview
  collisions, including late asynchronous results.
- Moved downloaded media into account-scoped OS cache directories; discarded
  untrustworthy shared legacy cache; enforced HTTPS-only media redirects,
  bounded downloads and timeouts.
- Migrated recent-download metadata to per-account secure storage. No plaintext
  fallback on keychain failure. Purge now removes media and metadata.
- Corrected Android/iOS databaseFactory to native sqflite, while desktop keeps
  sqflite_common_ffi.
- Disabled Google Fonts network fetches by default (local font import remains).
- Release Android Gradle build no longer falls back to debug signing.
- Added pinned rlottie bootstrap for source ZIP imports, Flutter/Rust CI gates,
  account-isolation widget tests and full manual QA/release checklists.

STATUS: static validation passed; Flutter/Rust compilation, Android APK,
WebRTC/VPN, Digital ID and encrypted main DB NOT verified/completed.

---

# LibeNet Nebula fork — implementation record

## Completed source changes

1. Unified display identity as **LibeNet Nebula** in Flutter, localization strings, Android, iOS, desktop packaging and native components.
2. Repackaged the app as `libenet_nebula` and the local Rust-backed transport plugin as `libenet_bridge` (distinct Dart package identifiers are necessary). Its network crate is `libenet_pulse`; the encrypted-message plugin is `libenet_crypto`.
3. Vendor the transport and crypto code directly under `native/` instead of downloading a transport Git tag during app builds. Updated bridge identifiers, package imports and native library names together.
4. Set Android application ID and namespace to `app.libenet.nebula`; rewired Kotlin package paths, method channels, launcher metadata, URI schemes, and Linux Wayland desktop identity.
5. Applied the owner's supplied black-space, ice-blue and luminous cyan identity to default Flutter color schemes, login hero, no-chat state, splash backgrounds and provisional platform launcher art.
6. Replaced the default accent with cyan and default theme with dark. User overrides and AMOLED mode remain available.
7. Removed original Firebase credentials and the Google Services Gradle plugin; Android FCM is explicitly opt-in via `LIBENET_ENABLE_FCM=true` after configuring the fork's own Firebase app and restoring the Gradle plugin. Local FKM socket notifications remain independently supported.
8. Separated update source from upstream releases: the fork only checks a configured LibeNet Nebula releases repository with `LIBENET_RELEASE_OWNER` and `LIBENET_RELEASE_REPO`.
9. Removed upstream Web Push domain dependency: owner-configured `LIBENET_WEB_PUSH_URL` is required for that optional flow.
10. Added static consistency verification, palette and update configuration unit tests, cross-platform developer documentation, Android build instructions, and CI build/test jobs.
11. Retained upstream GPL and MIT/Apache license notices and source acknowledgements in `ATTRIBUTION.md`.

## Nebula naming

- Product: **LibeNet Nebula**; product name: **Nebula**.
- Android application ID, iOS/macOS bundle ID, Linux application ID: `app.libenet.nebula`.
- Flutter package: `libenet_nebula`; local FFI: `libenet_bridge`; Rust protocol crate: `libenet_pulse`; message crypto: `libenet_crypto`.
- Android build flavor: `nebula`. The network core is a library, **not a server**.

## Not verified / must be tested before distribution

- The Flutter/Dart SDK and Rust toolchain are not installed in the editing environment. No APK, iOS app, Windows binary, Linux executable, or Rust library has been successfully compiled here.
- Live MAX login, chat, media, voice/video, notifications, deep links and reconnects must be tested against actual devices and services.
- Existing inherited bug reports are **not** represented as resolved without reproduction and tests.
- Android release signing defaults to debug when no `android/key.properties` is supplied: replace with the owner's own signing key before distributing.
- FCM and web push require independently owned credentials/infrastructure; the code deliberately avoids publishing another application's secrets or release URL.
- Current logo-based platform icons are temporary; the owner plans a purpose-designed launcher icon.

## Privacy / compatibility hardening pass

12. Diagnostics and network packet capture now require local debug opt-in;
    release builds suppress Flutter debug output and stop writing session logs.
13. HTTPS mini-app navigation and callback hostname allowlists added,
    third-party cookies off, Digital ID JS console logs removed.
14. Cleartext traffic/Android backup disabled and unapproved NFC identity
    emulation turned off; insecure TLS disabled for normal builds.
15. Unrequested HTTP IP-geolocation and third-party avatar debug requests
    removed; presence polling and preview fetch default off.
16. Private Digital ID API impersonation removed; explicit unsupported
    native adapter and official-service handoff UI added.
17. Static security audit and URL policy tests added. CI gains scheduled
    upstream review with manual approval on changes, no untested auto-merge.
18. Live MAX features, government document access and privacy on remote
    servers remain unverified; no evidence-based claim otherwise.

## Privacy Center v2

- New on-device `NebulaPrivacy` settings and Android platform bridge; strict profile in `LibeNetSettingsScreen`.
- Local Android notification content and sender are hidden by default in **both** Dart FKM and native FCM/FKM handling; live notification caches are cleared on opt-out.
- Local phonebook display now requires explicit opt-in; cached names are purged on disable.
- Screenshots can be blocked with Android `FLAG_SECURE`, applied before first frame on Activity restart.
- Production VPN bypass blocked; native call labels and lockscreen notification privacy hardened.
- Additional static invariants and Flutter preference regression tests added.
- No claim of installed APK, server privacy, official Digital ID or successful new MAX feature execution.

## VPN safety update

- Removed the Android VPN interface scanner, network bypass platform channel, Dart VPN bypass service/UI and session binding code.
- Default DNS behavior of `libenet_pulse` follows system resolver; third-party DoH is behind `external-doh` Rust feature.
- Added static tests under `scripts/check_vpn_privacy.py` and protocol limitations under `docs/VPN_PRIVACY.md`.
- No MAX server-side VPN restrictions were tested or bypassed.

## External source review + protected local caches (2026-12-11)

- Audited six user-provided client and protocol source archives, documented license boundaries and explicit telemetry/VPN-bypass risks in `docs/SOURCE_REVIEW_2026-12-11.md`.
- Migrated chat drafts away from plaintext SharedPreferences to secure platform storage without plaintext fallback. The privacy screen warns if persistence is unavailable.
- Removed persistent contact presentation caches and wipe the old plaintext `contact_cache_v1` preference on startup.
- Added one Flutter cache-migration regression test and a static source guard.
- This does not encrypt the primary SQLite message database or establish live MAX compatibility.


### Feature Fusion — 2026-12-11

- Added opt-in local PBKDF2 PIN screen lock; 6–12 digits, random salt, verifier
  in Flutter secure storage; startup/background lock and throttled attempts.
- Added app-switcher privacy overlay, enabled by default.
- Added local external link classification + consent, with suspicious-host
  and dangerous-scheme rejection and no third-party reputation lookups.
- Added typing indicator suppression by default across chat, comments and files.
- Added read-only session/connection dashboard and opt-in manual outbox retry UI.
- Added permission review that reads OS status without requesting access.
- Added protocol/opcode and feature structural regression checks, Dart tests.
- Kept existing protocol core and chat modules, avoiding unsafe wholesale merges.
- Source provenance and test limitations: `docs/FEATURE_FUSION.md`.

## v3 — Backup and app-switcher privacy

- Added iOS native switcher cover with the existing `switcherShield` preference;
  native UIKit events now mask screen contents before background snapshots.
- iOS: marked SQLite database as excluded from iCloud backups, disabled Files/iTunes
  exposure, and moved new-install databases to Application Support. Existing
  Documents database files remain for safe backwards compatibility.
- Android: explicit cloud, legacy and device-to-device data extraction exclusions.
- SQLite: secure deletion of future rows, in-memory SQL temp pages, and best-effort
  WAL checkpoint when an account is removed.
- Added `check_privacy_backups.py` and macOS Swift source syntax CI.
- Does not implement SQLCipher, block all OS-level forensic extraction, guarantee
  MAX server-side privacy, or certify live builds.


## Privacy & Stability v4 (2026-12-11)

- Removed account data transactionally from every account-scoped SQLite table,
  without relying on the platform's foreign-key pragma.
- Purged per-account drafts, archive flags, encryption preferences, chat keys,
  local wallpapers and webapp credentials. Also cleared cloud-storage cached
  links, digital-ID token and per-account device profile.
- Serialized concurrent per-chat preference saves to avoid stale overwrites.
- Constrained wallpaper file deletion to the private wallpaper directory.
- Stopped desktop's legacy `.db` copy migration because it could omit WAL data;
  the legacy database is read in place until a tested backup/migration exists.
- Excluded the iOS Application Support directory containing new SQLite files
  from iCloud backups, including sidecars created after the first open.
- Added real SQLite purge scenario tests and the Dart settings regression test.
- SQLCipher remains a scoped unimplemented migration: it is not enabled in v4.


## Privacy & Stability v5 — multi-account contact isolation (2026-12-11)

- Fixed v23 contact collision: previously `contacts.id` was globally unique,
  allowing a sync of one account to erase another account's cached contact.
- Raised the SQLite schema to **v24**, using `(account_id, id)` as the contacts
  primary key and an atomic, row-count-checked migration from legacy tables.
- Contact sync batches now run as transactions to avoid partially applied
  updates after failures.
- Added independent Dart/FFI tests and real SQLite SQL tests for cross-account
  records, migration interruption/rollback, index preservation and upgrades.
- Clears cached contact-photo URLs and blocked flags when switching sessions,
  so an account cannot inherit the preceding account's photo metadata.
- No SQLCipher or new MAX protocol capability is claimed. Runtime compilation
  and real device login remain unverified in this environment.


## Consolidated source candidate — account-safe media, build gates

- Moved downloaded media into account-scoped OS-cache directories, wiping the
  unowned legacy flat cache instead of guessing its ownership.
- Redirect-aware HTTPS-only downloads, size limits and timeout checks; bounded
  cache size and invalidated downloads on account cache purge.
- Moved download-history metadata into per-account platform secure storage and
  deleted legacy shared preference metadata without assigning it to any login.
- Bound encrypted-photo requests and their cached results to the originally
  requesting account, including after asynchronous identity changes.
- Prevented cross-account reuse of cached decrypted message/photo notifiers.
- Added account cache cleanup, native SQLite-on-mobile / FFI-on-desktop
  routing, default-off network font fetching and explicit release signing.
- Added Flutter regression tests, CI debug APK build gate, pinned native
  rlottie bootstrap and complete end-to-end QA matrix.
- Corrected the README release signing instructions to match Gradle code.
- Verification: Python source/SQLite checks passed. Flutter analyzer,
  Flutter tests, Cargo checks, APK, MAX login and privacy traffic capture are
  **not** verified in this source-only environment. Primary SQLite remains
  plaintext; SQLCipher and official Digital ID are not implemented.


## Integrated checkpoint — 11 December 2026

- Experimental, opt-in Android/iOS SQLCipher staging/export with secure installation key, migration checks, WAL handling and fail-closed key loss behavior.
- TURN-only P2P WebRTC user toggle, with no silent fallback to direct candidates.
- Media URL policy rejects local/hostname/IP URL destinations and HTTP redirects.
- Branded Nebula Trust Center screen with explicit privacy scope and server limits.
- Android emulator SQLCipher device-test job, R8 rule and integrated release guard.
- **Not verified:** Flutter/Cargo builds, iOS/Android runtime, current MAX behavior. SQLCipher off by default; desktop DB remains plaintext.

## Source integrity pass — 2026-12-12

- FKM deletion parity (single and bulk) independent of archive retention.
- Stronger immutability for deleted-message metadata on history refresh.
- Chunked archive pruning beyond the former 50,000-row limit.
- Staged, size-checked vault media copies and delayed orphan-file cleanup.
- Redacted FKM exception logging and new archive-integrity stress test.
- See `docs/ARCHIVE_INTEGRITY_2026-12-12.md` for the actual verification boundary.


## 12 December 2026 · Nebula Studio v0.2.0 source checkpoint

- Routed all eight requested modules through a new responsive Studio page in Settings; accessible animations respect Reduce Motion.
- Added per-account read-only SQLite text/edit-history search with literal LIKE escaping, date/deleted/edited filters, bounded results and account-switch cancellation.
- Added session-scoped, opt-in MAX opcode/command metadata inspector, counters and redacted export; no wire payload or external probes; stop capture on account switch.
- Added process-local background connection, push and deletion counters and existing FKM settings/OS permission panel.
- Centralized honest SQLCipher status, screen lock and backup cautions in Privacy Vault and linked system permission reader.
- Added typed built-in-module registry, no external executable plugin loading.
- Added standalone Dart tests and source/SQLite regression gate in GitHub Actions.
- Not verified: Flutter/Rust compilation, APK, network calls on real MAX, actual SQLCipher conversion or complete redesign of legacy screens.

## Nebula Design Kit (source preview, December 2026)

- Added `NebulaDesignTokens` as light/dark `ThemeExtension` values, preserving the existing dynamic-accent Material 3 infrastructure.
- Created reusable `NebulaPanel`, `NebulaFeatureCard` and `NebulaHeroPanel` widgets, with no remote fonts or new packages.
- Migrated the Nebula Studio dashboard to shared components.
- Added a live design gallery behind **Nebula Studio → Nebula UI**; existing appearance settings remain one tap away.
- Included visual references and upstream license/version restrictions in `docs/DESIGN_SYSTEM_ADOPTION.md`.
- Added a UI token/widget test and a static wiring check, included in CI.
- No bundled Forui or shadcn_flutter dependency: their current releases need a Flutter SDK newer than this project's pinned 3.44.3.
- No chat-message screens, login screens or calling UI were restyled in this pass; the next rollout must follow real Flutter compilation and device screenshots.

## 0.2.2+7 — Chat Skins & Contrast Guard (12 December 2026)

- Added a fully local, account-and-chat-specific theme picker to the conversation
  menu. Eight presets and the owner's saved Theme Studio profiles are supported.
- Chat theme snapshots are stored in the platform secure store, never sent to
  MAX. A normal/inherited option removes the override.
- The override is applied only to the chat's nested Material Theme / Nebula
  ThemeExtension, preserving other conversations and the global theme.
- Purges saved chat skins after confirmed chat deletion and account deletion.
- Added a five-pair text contrast checker (WCAG 4.5:1 target), with an optional
  one-tap local text-color correction and honest limits for translucent glass.
- Added Flutter unit/widget tests and CI source invariants. The current environment
  cannot compile Flutter or validate the actual device runtime.

Research: Telegram's per-chat themes, Flutter scoped ThemeData / ThemeExtension,
and Flutter WCAG readability guidance. No third-party source was copied.


## v0.2.3+8 — Editorial UI refinement (source candidate)

- The default LibeNet palette now uses restrained charcoal surfaces and a single muted teal action color rather than neon panels.
- Default visual style is flat Material, not glossy. Existing saved user choices are preserved.
- Nebula Studio is a grouped, typography-first tool directory rather than eight oversized dashboard cards.
- Nebula-specific surfaces no longer use shadows or gradients by default. Liquid Glass is still independently selectable.
- Reworked the design gallery as actual Flutter typography and message examples driven by theme tokens.
- Settings cards have a quiet, border-only path for Material mode; old glossy themes remain available.
- New static regression gate: `scripts/check_editorial_ui.py`.
- Does not claim a rendered device preview or full Flutter compilation.
