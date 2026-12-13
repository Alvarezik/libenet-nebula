import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/storage/contacts_schema.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;
  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute('CREATE TABLE profile (id INTEGER PRIMARY KEY)');
    await db.execute('INSERT INTO profile (id) VALUES (1), (2)');
    await db.execute('PRAGMA foreign_keys = ON');
  });
  tearDown(() async => db.close());

  Future<void> insertContact(int accountId, int id, String name) async {
    await db.insert('contacts', {
      'account_id': accountId,
      'id': id,
      'first_name': name,
      'phone': accountId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  test('new installs keep identical contact IDs for different accounts', () async {
    await db.execute(ContactsSchema.createSql);
    await insertContact(1, 88, 'Alice');
    await insertContact(2, 88, 'Bob');
    await insertContact(2, 88, 'Bob Updated');
    final rows = await db.query('contacts', orderBy: 'account_id');
    expect(rows.length, 2);
    expect(rows.map((row) => row['first_name']), ['Alice', 'Bob Updated']);
  });

  test('v23 migration preserves contacts and their account ownership', () async {
    // Exact v23 columns and old globally unique ID. The migration must work
    // without deleting the original copy or resetting existing contact data.
    await db.execute('''
      CREATE TABLE contacts (
        id INTEGER PRIMARY KEY,
        account_id INTEGER NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
        first_name TEXT NOT NULL, last_name TEXT, phone INTEGER NOT NULL,
        photo_id INTEGER, base_url TEXT, base_raw_url TEXT,
        update_time INTEGER NOT NULL DEFAULT 0, options TEXT,
        account_status INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX idx_contacts_account ON contacts(account_id)');
    await insertContact(1, 88, 'Alice');
    await insertContact(2, 99, 'Bob');
    await db.transaction((txn) async => ContactsSchema.migrateV24(txn));
    await insertContact(2, 88, 'Bob Shared ID');
    final rows = await db.query('contacts', orderBy: 'account_id, id');
    expect(rows.length, 3);
    expect(rows.map((r) => r['first_name']), ['Alice', 'Bob Shared ID', 'Bob']);
    final indexes = await db.rawQuery('PRAGMA index_list(contacts)');
    expect(indexes.any((r) => r['name'] == 'idx_contacts_account'), true);
    final problems = await db.rawQuery('PRAGMA foreign_key_check');
    expect(problems, isEmpty);
  });

  test('failed v23 migration rolls back the original contacts table', () async {
    await db.execute('''
      CREATE TABLE contacts (
        id INTEGER PRIMARY KEY,
        account_id INTEGER NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
        first_name TEXT NOT NULL, last_name TEXT, phone INTEGER NOT NULL,
        photo_id INTEGER, base_url TEXT, base_raw_url TEXT,
        update_time INTEGER NOT NULL DEFAULT 0, options TEXT,
        account_status INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await insertContact(1, 13, 'Existing');
    // A damaged legacy record can be present if foreign key enforcement
    // was disabled by an earlier client version. Do not destroy that table.
    await db.execute('PRAGMA foreign_keys = OFF');
    await insertContact(777, 14, 'Legacy Orphan');
    await db.execute('PRAGMA foreign_keys = ON');
    await expectLater(
      db.transaction((txn) async => ContactsSchema.migrateV24(txn)),
      throwsA(isA<DatabaseException>()),
    );
    final rows = await db.query('contacts', orderBy: 'id');
    expect(rows.length, 2);
    expect(rows.first['first_name'], 'Existing');
    final remaining = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE name = 'contacts_v24_migrating'",
    );
    expect(remaining, isEmpty);
  });
}
