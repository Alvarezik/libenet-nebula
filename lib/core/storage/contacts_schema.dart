import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Per-account contact records. Remote contact IDs are not unique across
/// locally signed-in accounts, because different accounts can assign different
/// contact presentation data to the same remote identity.
class ContactsSchema {
  static const createSql = '''
    CREATE TABLE contacts (
      id           INTEGER NOT NULL,
      account_id   INTEGER NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
      first_name   TEXT    NOT NULL,
      last_name    TEXT,
      phone        INTEGER NOT NULL,
      photo_id     INTEGER,
      base_url     TEXT,
      base_raw_url TEXT,
      update_time  INTEGER NOT NULL DEFAULT 0,
      options      TEXT,
      account_status INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (account_id, id)
    )
  ''';

  /// Migrate v23's globally unique contact ID to a per-account composite key.
  ///
  /// The previous schema silently removed another account's copy of a contact
  /// on INSERT OR REPLACE. This table rebuild runs inside sqflite's upgrade
  /// transaction, so a failed copy does not remove the original table.
  static Future<void> migrateV24(DatabaseExecutor db) async {
    const migrating = 'contacts_v24_migrating';
    await db.execute(createSql.replaceFirst(
      'CREATE TABLE contacts (',
      'CREATE TABLE $migrating (',
    ));
    await db.execute('''
      INSERT INTO contacts_v24_migrating
        (id, account_id, first_name, last_name, phone, photo_id,
         base_url, base_raw_url, update_time, options, account_status)
      SELECT id, account_id, first_name, last_name, phone, photo_id,
             base_url, base_raw_url, update_time, options, account_status
      FROM contacts
    ''');
    final oldCount = await db.rawQuery('SELECT COUNT(*) AS n FROM contacts');
    final newCount = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM contacts_v24_migrating',
    );
    if (oldCount.isEmpty ||
        newCount.isEmpty ||
        oldCount.first['n'] != newCount.first['n']) {
      throw StateError('Contact migration could not preserve all rows');
    }
    await db.execute('DROP TABLE contacts');
    await db.execute('ALTER TABLE contacts_v24_migrating RENAME TO contacts');
    // Dropping the old table also drops its indexes.
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_contacts_account ON contacts(account_id)',
    );
  }

}
