# Local account purge — Privacy & Stability v4

Removing an account now attempts to wipe:

- SQLite: `profile`, `messages`, `chat_participants`, `chats_cache`, `contacts`,
  `sync_state`, `webapp_storage`, `webapp_biometry` (transactionally).
- Authentication token (keychain / encrypted preference) and active selection.
- Stored draft text, chat archive status, encryption enabled switches, wallpapers.
- Per-chat message-encryption keys, mini-app secure storage and biometric tokens.
- Cloud-storage locally cached group ID and signed file-link cache.
- Historical `digital_id_biometry_token_<accountId>` if present.

SQLite purge uses explicit account predicates rather than trusting `ON DELETE
CASCADE`. A transaction rolls back if it fails. WAL checkpoint is attempted
afterward; a failed checkpoint is logged, not treated as proof of complete
physical erasure. All other stores are attempted even if one cleanup step
fails; an incomplete purge **raises a failure**. No deletion is issued against
MAX servers by this process.

The `PerChatJsonStore` persistence queue now prevents an earlier async save
from overwriting a more recent draft or preference. Wallpaper deletions are
limited to the app-owned wallpaper directory and reject traversal paths.

Caveats: downloaded media cache and global DownloadHistory are not yet
account-scoped. The independent WebPush session is not known to belong to the
account being removed, so it is **not revoked automatically**. Browser cookies
and OS backups predating this version are not wiped. Neither the app nor SQLite
can reliably overwrite previously freed flash sectors. SQLCipher has not yet
been installed; for now existing database pages remain plaintext while the
profile is signed in.

## Regression checks

- `python3 scripts/check_account_purge.py` runs real SQLite schema and deletion
  tests with `PRAGMA foreign_keys=ON` and `OFF`, including isolation for IDs
  `42` and `420`. It validates source wiring, not Dart runtime behavior.
- `flutter test test/nebula_account_purge_test.dart` exercises the Dart
  persistence and per-account preference isolation.
- `flutter analyze` and the full Android build remain mandatory before shipping.
