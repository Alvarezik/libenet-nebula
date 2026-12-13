# LibeNet Nebula — SQLCipher migration gate

Status (2026-12-11): **EXPERIMENTAL MOBILE IMPLEMENTATION, DISABLED BY DEFAULT**.
The Android/iOS driver uses `sqflite_sqlcipher: 3.4.1` only when
`--dart-define=LIBENET_ENABLE_SQLCIPHER=true` is set. Linux/Windows/macOS
remain plaintext SQLite. This code has NOT compiled on a real device here,
so do not claim that migration is verified or release it without successful
Android/iOS tests. The original migration checklist below remains the release gate.

## Required dependencies / design decisions

1. Select an audited SQLCipher-capable driver and bundle native SQLCipher for
   Android, iOS, Windows, Linux and macOS. `sqflite_sqlcipher` supports mobile
   but does not by itself solve the app's desktop `sqflite_common_ffi` path;
   avoid mixed encrypted and unencrypted drivers. Validate the version and
   linker/Pod conflicts with `sqflite` on iOS.
2. Generate a random per-installation database key and keep it in an OS-backed
   secret store. On systems without dependable hardware-backed protection,
   document limits. Never derive it from a predictable device identifier.
3. Add key-loss and restore tests. A missing key for an already-encrypted DB is
   a **hard failure**, not a reason to recreate or erase the user's database.
4. Keep a separately staged candidate database in app-private storage; do not
   overwrite the only surviving plaintext copy. Close / checkpoint writers,
   export with SQLCipher's `sqlcipher_export()` and a proper `KEY` parameter.
   **`PRAGMA rekey` cannot encrypt an ordinary SQLite database**.
5. Verify the candidate with the correct key, `PRAGMA cipher_integrity_check`,
   schema version, row counts and `PRAGMA foreign_key_check` before switching
   live file paths. Test power loss at each step. Store clear migration state,
   with a rollback option, without logging keys or message text.
6. Check backup/restore and lock behavior on all platforms. WAL/SHM and
   temporary files can still contain sensitive data during migration; secure
   wiping on flash storage cannot be guaranteed.
7. Only then enable SQLCipher in production and mark the capability tested.

## Tests to run before default rollout

- Blank install -> encrypted DB with a non-`SQLite format 3` header and expected schema.
- Existing `23`-schema plaintext DB -> all rows preserved, no schema regression.
- Crash before export, during export, after verification, before switchover ->
  app retains a recoverable source.
- Existing plaintext DB with active `-wal` -> no lost newest messages.
- Two accounts in one DB -> correct account isolation after migration.
- Wrong/missing key -> no auto-create, no silent fallback to plaintext.
- Android/iOS/macOS/Windows/Linux launch, reopen, keychain-denial scenarios.

References:
- <https://www.zetetic.net/sqlcipher/encrypting-plaintext-databases/>
- <https://www.zetetic.net/sqlcipher/sqlcipher-api/>
- <https://pub.dev/packages/sqflite_sqlcipher>
- <https://pub.dev/packages/sqflite_common_ffi>

Avoid relying on feature names in an upstream library; compilation and
on-device integration are the acceptance criteria.
