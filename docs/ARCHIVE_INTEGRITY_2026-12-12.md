# Deleted archive integrity: December 12, 2026

**Status: source changes and local SQLite tests only; Android/iOS builds not run.**

This pass strengthens the previous Nebula Deleted Messages vNext implementation without changing the protocol or enabling extra tracking:

1. FKM handles single-message `REMOVED` and bulk `notifMsgDelete` events consistently. It reconciles the local database even with archive preservation turned off. Duplicate events are intentionally idempotent.
2. `AppDatabase.saveMessages` never overwrites preserved fields on an already-deleted row during history refresh, including sender, chat, timestamp, text, edit history, and cached payload.
3. `pruneDeletedArchive` removes expired records in batches, including legacy records whose `deleted_at` is NULL, and enforces the configured maximum without the former 50,000-row scan limit. This is a transaction; related local media are removed after commit.
4. Vault attachment copies use a temporary `.part` file and check the copied byte count before publishing the hash-only target name. The cleanup never fetches missing files from MAX.
5. Crash-leftover archive objects are swept after a 24-hour grace period if they have no matching record in the account's SQLite archive. Scans are throttled to once per six hours, and do not read the contents or upload filenames.
6. Diagnostic warnings only include exception classes, not raw backend exception messages.

## Reproduction

```bash
python3 scripts/check_deleted_archive_integrity.py
python3 scripts/check_deleted_archive_explorer.py
python3 scripts/check_developer_suite.py
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --flavor nebula
```

The Python stress test exercises SQLite with 50,600 deleted records, more than the old scan limit, with FK checks on and off, nullable timestamps, malformed archive lists, and isolation of a second account. It simulates the SQL statements and asserts corresponding source contracts; it **does not** compile Dart or execute the actual Flutter SQLite driver.

## Required device verification

- Delete a message while archive retention is disabled, both via single `REMOVED` and bulk notifications; the record must disappear from local history.
- Delete after enabling archive preservation; verify cached media survives and opens offline. Interrupt a media copy; verify no truncated attachment appears under the final archive name.
- Force-stop between deleting an archive record and removing its media; after 24 hours and the next archive maintenance, unused vault files should be deleted.
- Refresh server history after preserving an archived message; verify sender/chat/timestamp/text/retained media did not change.
- Stress on a midrange Android device with 50,000+ entries; check runtime, ANR, memory and background battery impact.
- Verify no cross-account data and no direct connections outside VPN. No claim of invisibility to MAX servers.

The default SQLite database is still plaintext unless the experimental and device-verified SQLCipher path is explicitly enabled. These source changes are not a security certification.
