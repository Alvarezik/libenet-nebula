# Nebula v5 — Account-scoped contact IDs (schema v24)

## Evidence and impact

The v23 schema stored `contacts.id` as a global primary key. The existing
`saveContacts` method used `ConflictAlgorithm.replace`; signing into account B
and syncing contact X would erase account A's cached record for X. Cached
contact presentation data (user-chosen names/phone data) could silently be
lost across accounts. A real in-memory SQLite reproduction on the v23 schema
left only B's row after two account-scoped upserts of the same ID.

This was **not** server-side MAX contact sharing; it was a local SQLite
ownership mistake. No user account credentials are modified by this patch.

## Change

- New installs: `PRIMARY KEY (account_id, id)`.
- v23 and older: sqflite `onUpgrade` moves the old contacts table into a
  staged v24 table, checks the row count, then replaces the old schema within
  the existing upgrade transaction. No destructive reset.
- The migrated table gets the previous `idx_contacts_account` index back.
- `saveContacts` now wraps each multi-contact batch in a transaction.
- Cached contact-photo URLs and block status are dropped on session changes.
- `ContactsSchema` is a separate source unit so tests invoke the **same**
  SQL migration used by the application, not a duplicate implementation.

## Data preservation limits

Contacts already overwritten by the **old** global key cannot be reconstructed
from their local records. A subsequent authorized server sync for each account
may repopulate them. This migration neither invents nor re-uploads contact
records; it only preserves rows still present.

A legacy DB with orphaned contact references can fail the staged copy when
foreign keys are enforced. The upgrade transaction must roll back safely:
**do not silently create a blank database** if migration fails. Back up a
throwaway test database before running a device build; never test migration by
risking the only copy of a user's real profile.

## Verification

- `python3 scripts/check_contacts_migration.py` runs actual SQLite behavior
  against SQL extracted from `contacts_schema.dart`; includes FK on/off, new
  installs, collisions, index preservation and three simulated interruption
  points with rollback and retry.
- `flutter test test/nebula_contact_isolation_test.dart` covers the Dart
  migration and a foreign-key failure rollback (requires Flutter/FFI).
- `flutter analyze` and full Android/iOS builds remain necessary.

## Scope boundaries

This is **account isolation**, not database encryption. The main SQLite file
remains plaintext until a separately verified SQLCipher integration and
non-destructive migration are implemented. Server-side logs and metadata are
outside this patch's visibility.
