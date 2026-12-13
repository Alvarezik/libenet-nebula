# LibeNet Nebula: Privacy storage v3

## Threat model and scope

The goal is to reduce **client-side accidental exposure**: chat previews in
app-switcher snapshots, iOS Files document-sharing of an unencrypted database,
cloud/device-transfer copies of local history, and plaintext remnants of
**future** SQLite deletions. The client still communicates with MAX servers.
It cannot prevent server-side logging, traffic analysis, network egress-IP
recognition or authentication enforcement.

## Changes

1. **Android backups:** `android:allowBackup=false`, explicit `dataExtractionRules`
   with `cloud-backup` and `device-transfer` exclusions, and legacy
   `fullBackupContent` exclusions. Android devices and OEM variants must still
   be tested; a manifest flag is not a promise of physical-device behavior.
2. **iOS app switcher:** a native UIKit observer adds an opaque cover when
   `UIApplication.willResignActiveNotification` fires and removes it on
   `UIApplication.didBecomeActiveNotification`. Controlled by the existing
   switcher privacy toggle. It does not stop a camera recording the device.
3. **iOS local DB:** newly installed databases go to Application Support.
   Files/iTunes document sharing is disabled. Previously created DBs in
   Documents remain at their original path so the app does not risk losing
   WAL changes in an untested migration. The currently opened DB is marked as
   excluded from iCloud backups; sidecars present at that moment are marked.
   Later-created sidecars and other cached media still need a runtime audit.
4. **SQLite:** `secure_delete=ON` before future user-level operations, plus
   `temp_store=MEMORY`, without schema changes. On account removal, a
   best-effort WAL checkpoint is requested. This does NOT encrypt the DB,
   retroactively scrub free pages, erase flash snapshots, or remove OS backups
   created before this change.

## Validation in this environment

- `python3 scripts/check_privacy_backups.py`: checks Android XML and manifest;
  iOS source and Info.plist; validates a temporary SQLite database operation.
- `swiftc -frontend -parse ios/Runner/AppDelegate.swift`: **syntax only**, not
  Apple SDK typechecking or an iOS app build.
- All legacy static checks: import/path, FFI name, transport/protocol fixtures.

## Tests required on devices

- Android 12+ and Android 11: attempt a managed backup and D2D transfer and
  confirm the app's private chat state is not restored. Test ordinary upgrades.
- iOS: open the app switcher from an unlocked chat and verify only the opaque
  native cover is visible; disable the toggle and check reversible behavior.
- iOS: install fresh and verify DB path is Application Support; upgrade a
  populated installation and verify account, chats, media, pending outbox and
  call history still work. Check Files/iTunes cannot expose Documents.
- iOS: inspect DB/WAL backup resource values and iCloud restore behavior.
- All platforms: repeated account add/remove, offline reconnect, background
  notifications, calls, and SQLite schema migrations.

## SQLCipher migration is deliberately not improvised

A future encrypted-at-rest migration must ship platform-built SQLCipher
libraries for Android/iOS/desktop, generate the database key via OS-backed
secure storage, work across app reinstalls and backups under an explicit user
policy, and use an atomic copy-validate-swap migration including WAL state.
Run integrity and forced-interruption tests before replacing any existing
plaintext file. Do NOT encrypt the database bytes by hand or repurpose the
chat-message encryption key for database storage.
