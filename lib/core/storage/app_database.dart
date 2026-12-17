import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:libenet_nebula/core/storage/app_instance.dart';
import 'package:libenet_nebula/core/storage/contacts_schema.dart';
import 'package:libenet_nebula/core/utils/logger.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' show databaseFactorySqflitePlugin;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;

import 'nebula_cipher_database.dart';

class ProfileData {
  final int id;
  final String firstName;
  final String? lastName;
  final int phone;
  final int? photoId;
  final String? baseUrl;
  final String? baseRawUrl;
  final String country;
  final int accountStatus;
  final int updateTime;
  final List<int>? profileOptions;

  ProfileData({
    required this.id,
    required this.firstName,
    this.lastName,
    required this.phone,
    this.photoId,
    this.baseUrl,
    this.baseRawUrl,
    required this.country,
    required this.accountStatus,
    required this.updateTime,
    this.profileOptions,
  });

  factory ProfileData.stub(int id) => ProfileData(
    id: id,
    firstName: '',
    phone: 0,
    country: '',
    accountStatus: 0,
    updateTime: 0,
  );

  factory ProfileData.fromServerProfile(Map<dynamic, dynamic> profile) {
    final contact = profile['contact'];
    if (contact is! Map) {
      throw const FormatException('No contact in profile');
    }
    return ProfileData.fromServerMap(
      contact.cast<dynamic, dynamic>(),
      profileOptions: _parseProfileOptions(profile['profileOptions']),
    );
  }

  factory ProfileData.fromServerMap(
    Map<dynamic, dynamic> contact, {
    List<int>? profileOptions,
  }) {
    final names = contact['names'];
    String firstName = '';
    String? lastName;

    if (names is List && names.isNotEmpty) {
      final name =
          names.firstWhere(
                (n) => n is Map && n['type'] == 'ONEME',
                orElse: () => names.first,
              )
              as Map;
      firstName = (name['firstName'] as String?) ?? '';
      lastName = name['lastName'] as String?;
    }

    return ProfileData(
      id: (contact['id'] as num?)?.toInt() ?? 0,
      firstName: firstName,
      lastName: lastName,
      phone: (contact['phone'] as num?)?.toInt() ?? 0,
      photoId: (contact['photoId'] as num?)?.toInt(),
      baseUrl: contact['baseUrl']?.toString(),
      baseRawUrl: contact['baseRawUrl']?.toString(),
      country: contact['country']?.toString() ?? '',
      accountStatus: (contact['accountStatus'] as num?)?.toInt() ?? 0,
      updateTime: (contact['updateTime'] as num?)?.toInt() ?? 0,
      profileOptions:
          profileOptions ?? _parseProfileOptions(contact['profileOptions']),
    );
  }

  static List<int>? _parseProfileOptions(dynamic raw) {
    if (raw is! List) return null;
    final options = raw
        .map((e) => e is int ? e : int.tryParse(e.toString()))
        .whereType<int>()
        .toList();
    return options.isEmpty ? null : options;
  }

  factory ProfileData.fromDbRow(Map<String, dynamic> row) {
    final profileOptionsStr = row['profile_options'] as String?;
    List<int>? profileOptions;
    if (profileOptionsStr != null && profileOptionsStr.isNotEmpty) {
      try {
        profileOptions = profileOptionsStr
            .split(',')
            .where((e) => e.trim().isNotEmpty)
            .map((e) => int.parse(e.trim()))
            .toList();
      } catch (_) {
        profileOptions = null;
      }
    }
    return ProfileData(
      id: row['id'] as int,
      firstName: (row['first_name'] as String?) ?? '',
      lastName: row['last_name'] as String?,
      phone: (row['phone'] as int?) ?? 0,
      photoId: row['photo_id'] as int?,
      baseUrl: row['base_url'] as String?,
      baseRawUrl: row['base_raw_url'] as String?,
      country: (row['country'] as String?) ?? '',
      accountStatus: (row['account_status'] as int?) ?? 0,
      updateTime: (row['update_time'] as int?) ?? 0,
      profileOptions: profileOptions,
    );
  }

  Map<String, dynamic> toDbRow({bool isActive = false}) => {
    'id': id,
    'first_name': firstName,
    'last_name': lastName,
    'phone': phone,
    'photo_id': photoId,
    'base_url': baseUrl,
    'base_raw_url': baseRawUrl,
    'country': country,
    'account_status': accountStatus,
    'update_time': updateTime,
    'is_active': isActive ? 1 : 0,
    'profile_options': profileOptions?.join(','),
  };
}

abstract class SyncKey {
  static const chatsSync = 'chats_sync';
  static const contactsSync = 'contacts_sync';
  static const callsSync = 'calls_sync';
  static const draftsSync = 'drafts_sync';
  static const bannersSync = 'banners_sync';
  static const presenceSync = 'presence_sync';
  static const lastLogin = 'last_login';
  static const configHash = 'config_hash';
  static const chatCacheFingerprint = 'chat_cache_fingerprint';
  static const serverTime = 'server_time';
  static const loginInfo = 'login_info';
}

class AppDatabase {
  static Database? _db;

  static String? _mobileDbDir;

  static Future<void> init() async {
    if (Platform.isAndroid || Platform.isIOS) {
      // Native sqlite on mobile; do not rely on a separately bundled FFI
      // libsqlite3 that may be absent from an APK or iOS framework.
      databaseFactory = databaseFactorySqflitePlugin;
      _mobileDbDir = await databaseFactory.getDatabasesPath();
    } else {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  static Future<Database>? _opening;

  static Future<Database> get _instance {
    final current = _db;
    if (current != null) return Future<Database>.value(current);
    return _opening ??= _openOnce();
  }

  static Future<Database> _openOnce() async {
    try {
      final db = await _open();
      _db = db;
      return db;
    } catch (_) {
      // The caller receives the error once. Don't complete an otherwise
      // unobserved Completer with an additional asynchronous error.
      _opening = null;
      rethrow;
    }
  }

  static Future<String> _databasesDir() async {
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      final dir = await getApplicationSupportDirectory();
      return dir.path;
    }
    return _mobileDbDir ??= await databaseFactorySqflitePlugin
        .getDatabasesPath();
  }

  /// Existing desktop databases may have live -wal/-shm sidecars. Copying
  /// only the main .db silently drops committed transactions. Until a tested
  /// SQLite backup migration exists, keep using the complete legacy database
  /// in place instead of pretending a file copy is an atomic migration.
  static Future<String> _resolveLegacyDbPath(String target) async {
    if (AppInstance.isNamed) return target;
    if (!(Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
      return target;
    }
    if (await File(target).exists()) return target;
    try {
      final legacy = File(join(await getDatabasesPath(), 'libenet.db'));
      if (legacy.path != target && await legacy.exists()) {
        logger.i('[db] loading existing legacy cache in place');
        return legacy.path;
      }
    } catch (_) {
      logger.w('[db] unable to resolve legacy database location');
    }
    return target;
  }

  static Future<Database> _open() async {
    final filename = 'libenet${AppInstance.suffix}.db';
    final dbPath = await _databasesDir();
    // Older iOS builds stored SQLite in Documents, which can become visible
    // through iTunes/Files sharing. Preserve existing data without an unsafe
    // multi-file WAL migration, but place fresh databases in Application Support.
    var dir = dbPath;
    if (Platform.isIOS) {
      final legacyPath = join(dbPath, filename);
      final legacyExists = await File(legacyPath).exists() ||
          await File(NebulaCipherDatabase.encryptedPath(legacyPath)).exists();
      if (!legacyExists) {
        dir = (await getApplicationSupportDirectory()).path;
      }
    }
    await Directory(dir).create(recursive: true);
    final target = await _resolveLegacyDbPath(join(dir, filename));
    final cipherLocation = await NebulaCipherDatabase.prepare(target);
    // Both branches share onCreate/onUpgrade callbacks. SQLCipher is opt-in
    // on mobile until tested with a real device and existing user data.
    final db = await (cipherLocation == null
      ? openDatabase(
          target,
          version: 25,
          onOpen: _configureOpen,
          onCreate: (db, _) => _createTables(db),
          onUpgrade: _upgrade,
        )
      : cipher.openDatabase(
          cipherLocation.path,
          password: cipherLocation.password,
          version: 25,
          onOpen: _configureOpen,
          onCreate: (db, _) => _createTables(db),
          onUpgrade: _upgrade,
        ));
    if (cipherLocation != null) {
      try {
        await NebulaCipherDatabase.finishMigration(cipherLocation, db);
      } catch (_) {
        await db.close();
        rethrow;
      }
    }
    if (Platform.isIOS) {
      try {
        await const MethodChannel('app.libenet.nebula/privacy')
            .invokeMethod<bool>(
              'excludeDatabaseFromBackup',
              cipherLocation?.path ?? target,
            );
      } on MissingPluginException {
        logger.w('[db] iOS cache backup protection bridge unavailable');
      } on PlatformException {
        logger.w('[db] unable to mark iOS cache as not backed up');
      }
    }
    return db;
  }

  static Future<void> _configureOpen(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
    await db.rawQuery('PRAGMA secure_delete = ON');
    await db.rawQuery('PRAGMA temp_store = MEMORY');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_deleted_sender ON messages(account_id, deleted, sender_id, deleted_at DESC)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_deleted_chat ON messages(account_id, deleted, chat_id, deleted_at DESC)');
  }

  static Future<void> _upgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _addColumnIfMissing(
        db,
        'profile',
        'is_active',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute('DROP TABLE IF EXISTS sync_state');
      await db.execute(_syncStateSchema);
    }
    if (oldVersion < 3) {
      await db.execute(_chatsCacheSchema);
    }
    if (oldVersion < 4) {
      await db.execute(ContactsSchema.createSql);
    }
    if (oldVersion < 5) {
      await db.execute('DROP TABLE IF EXISTS chats_cache');
      await db.execute(_chatsCacheSchema);
    }
    if (oldVersion < 6) {
      await db.execute(_messagesSchema);
    }
    if (oldVersion < 7) {
      await _addColumnIfMissing(db, 'profile', 'profile_options', 'TEXT');
    }
    if (oldVersion < 8) {
      await _addColumnIfMissing(db, 'chats_cache', 'participants', 'TEXT');
    }
    if (oldVersion < 9) {
      await _addColumnIfMissing(db, 'contacts', 'options', 'TEXT');
      await _addColumnIfMissing(db, 'chats_cache', 'options', 'TEXT');
    }
    if (oldVersion < 10) {
      await _addColumnIfMissing(db, 'chats_cache', 'owner', 'INTEGER');
      await _addColumnIfMissing(db, 'chats_cache', 'admins', 'TEXT');
    }
    if (oldVersion < 11) {
      await _createIndexes(db);
    }
    if (oldVersion < 12) {
      await _addColumnIfMissing(
        db,
        'chats_cache',
        'last_msg_status',
        'TEXT',
      );
    }
    if (oldVersion < 13) {
      await _addColumnIfMissing(
        db,
        'messages',
        'deleted',
        'INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 14) {
      await _addColumnIfMissing(
        db,
        'chats_cache',
        'in_list',
        'INTEGER NOT NULL DEFAULT 1',
      );
    }
    if (oldVersion < 15) {
      await _addColumnIfMissing(db, 'messages', 'edit_history', 'TEXT');
    }
    if (oldVersion < 16) {
      await _addColumnIfMissing(
        db,
        'chats_cache',
        'last_msg_elements',
        'TEXT',
      );
    }
    if (oldVersion < 17) {
      await db.execute(_chatParticipantsSchema);
      await _createChatParticipantsIndex(db);
      await _backfillChatParticipants(db);
    }
    if (oldVersion < 18) {
      await _addColumnIfMissing(
        db,
        'chats_cache',
        'pinned_msg_id',
        'INTEGER',
      );
      await _addColumnIfMissing(
        db,
        'chats_cache',
        'pinned_msg_text',
        'TEXT',
      );
      await _addColumnIfMissing(
        db,
        'chats_cache',
        'pinned_msg_time',
        'INTEGER',
      );
    }
    if (oldVersion < 19) {
      await _addColumnIfMissing(
        db,
        'chats_cache',
        'pinned_msg_is_preview',
        'INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 20) {
      await _addColumnIfMissing(
        db,
        'chats_cache',
        'last_mention_msg_id',
        'INTEGER',
      );
    }
    if (oldVersion < 21) {
      await _addColumnIfMissing(
        db,
        'chats_cache',
        'last_msg_preview',
        'TEXT',
      );
    }
    if (oldVersion < 22) {
      await db.execute(_webAppStorageSchema);
      await db.execute(_webAppBiometrySchema);
    }
    if (oldVersion < 23) {
      await _addColumnIfMissing(
        db,
        'contacts',
        'account_status',
        'INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 24) {
      await ContactsSchema.migrateV24(db);
    }
    if (oldVersion < 25) {
      await _addColumnIfMissing(db, 'messages', 'deleted_at', 'INTEGER');
      await _addColumnIfMissing(db, 'messages', 'archived_media', 'TEXT');
      await db.rawUpdate('UPDATE messages SET deleted_at = ? WHERE deleted = 1 AND deleted_at IS NULL', [DateTime.now().millisecondsSinceEpoch]);
      await db.execute('CREATE INDEX IF NOT EXISTS idx_deleted_archive '
        'ON messages(account_id, deleted, deleted_at DESC)');
    }

  }

  static Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE profile (
        id           INTEGER PRIMARY KEY,
        first_name   TEXT    NOT NULL,
        last_name    TEXT,
        phone        INTEGER NOT NULL,
        photo_id     INTEGER,
        base_url     TEXT,
        base_raw_url TEXT,
        country      TEXT    NOT NULL DEFAULT '',
        account_status INTEGER NOT NULL DEFAULT 0,
        update_time  INTEGER NOT NULL DEFAULT 0,
        is_active    INTEGER NOT NULL DEFAULT 0,
        profile_options TEXT
      )
    ''');
    await db.execute(_syncStateSchema);
    await db.execute(_chatsCacheSchema);
    await db.execute(ContactsSchema.createSql);
    await db.execute(_messagesSchema);
    await db.execute(_chatParticipantsSchema);
    await db.execute(_webAppStorageSchema);
    await db.execute(_webAppBiometrySchema);
    await _createIndexes(db);
    await db.execute('CREATE INDEX IF NOT EXISTS idx_deleted_archive ON messages(account_id, deleted, deleted_at DESC)');
    await _createChatParticipantsIndex(db);
  }

  static Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final exists = info.any((row) => row['name'] == column);
    if (exists) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  static Future<void> _createIndexes(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_messages_chat ON messages(account_id, chat_id, time DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_chats_account ON chats_cache(account_id, last_event_time DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_contacts_account ON contacts(account_id)',
    );
  }

  static Future<void> _createChatParticipantsIndex(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_chat_participants_lookup '
      'ON chat_participants(account_id, participant_id, chat_id)',
    );
  }

  static List<int> _participantIdsFromRaw(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const [];
      final ids = <int>[];
      for (final key in decoded.keys) {
        final id = key is int ? key : int.tryParse(key.toString());
        if (id != null) ids.add(id);
      }
      return ids;
    } catch (_) {
      return const [];
    }
  }

  static Future<void> _backfillChatParticipants(Database db) async {
    final chats = await db.query(
      'chats_cache',
      columns: ['id', 'account_id', 'participants'],
      where: "type = 'DIALOG'",
    );
    final batch = db.batch();
    for (final chat in chats) {
      final accountId = chat['account_id'];
      final chatId = chat['id'];
      if (accountId is! int || chatId is! int) continue;
      for (final pid in _participantIdsFromRaw(chat['participants'])) {
        batch.insert('chat_participants', {
          'account_id': accountId,
          'chat_id': chatId,
          'participant_id': pid,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
    await batch.commit(noResult: true);
  }

  static const _syncStateSchema = '''
    CREATE TABLE sync_state (
      account_id INTEGER NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
      key        TEXT    NOT NULL,
      value      TEXT    NOT NULL,
      PRIMARY KEY (account_id, key)
    )
  ''';

  static const _chatsCacheSchema = '''
    CREATE TABLE chats_cache (
      id              INTEGER NOT NULL,
      account_id      INTEGER NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
      type            TEXT    NOT NULL,
      title           TEXT,
      icon_url        TEXT,
      last_msg_id     INTEGER,
      last_msg_time   INTEGER,
      last_msg_text   TEXT,
      last_msg_elements TEXT,
      last_msg_preview TEXT,
      last_msg_sender INTEGER,
      last_msg_status TEXT,
      unread_count    INTEGER NOT NULL DEFAULT 0,
      last_event_time INTEGER NOT NULL DEFAULT 0,
      cached_at       INTEGER NOT NULL,
      fav_index       INTEGER,
      dont_disturb_until INTEGER NOT NULL DEFAULT 0,
      is_online       INTEGER NOT NULL DEFAULT 0,
      seen_time       INTEGER NOT NULL DEFAULT 0,
      participants    TEXT NOT NULL DEFAULT "",
      options         TEXT,
      owner           INTEGER,
      admins          TEXT,
      in_list         INTEGER NOT NULL DEFAULT 1,
      pinned_msg_id   INTEGER,
      pinned_msg_text TEXT,
      pinned_msg_time INTEGER,
      pinned_msg_is_preview INTEGER NOT NULL DEFAULT 0,
      last_mention_msg_id INTEGER,
      PRIMARY KEY (id, account_id)
    )
  ''';

  static const _chatParticipantsSchema = '''
    CREATE TABLE chat_participants (
      account_id     INTEGER NOT NULL,
      chat_id        INTEGER NOT NULL,
      participant_id INTEGER NOT NULL,
      PRIMARY KEY (account_id, chat_id, participant_id),
      FOREIGN KEY (chat_id, account_id)
        REFERENCES chats_cache (id, account_id) ON DELETE CASCADE
    )
  ''';

  static const _messagesSchema = '''
    CREATE TABLE messages (
      id         TEXT    NOT NULL,
      account_id INTEGER NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
      chat_id    INTEGER NOT NULL,
      sender_id  INTEGER NOT NULL,
      text       TEXT,
      time       INTEGER NOT NULL,
      status     TEXT,
      payload    TEXT,
      deleted    INTEGER NOT NULL DEFAULT 0,
      deleted_at INTEGER,
      archived_media TEXT,
      edit_history TEXT,
      PRIMARY KEY (id, account_id),
      FOREIGN KEY (chat_id, account_id) REFERENCES chats_cache (id, account_id) ON DELETE CASCADE
    )
  ''';

  static const _webAppStorageSchema = '''
    CREATE TABLE webapp_storage (
      account_id INTEGER NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
      bot_id     INTEGER NOT NULL,
      key        TEXT    NOT NULL,
      value      TEXT    NOT NULL,
      PRIMARY KEY (account_id, bot_id, key)
    )
  ''';

  static const _webAppBiometrySchema = '''
    CREATE TABLE webapp_biometry (
      account_id       INTEGER NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
      bot_id           INTEGER NOT NULL,
      access_requested INTEGER NOT NULL DEFAULT 0,
      access_granted   INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (account_id, bot_id)
    )
  ''';

  static Future<void> saveProfile(
    ProfileData profile, {bool isActive = true}
  ) async {
    final db = await _instance;
    final row = profile.toDbRow(isActive: isActive);
    final cols = row.keys.toList();
    final updates = cols.where((c) => c != 'id').toList();
    await db.transaction((txn) async {
      await txn.rawUpdate('UPDATE profile SET '
          '${updates.map((c) => '$c = ?').join(', ')} WHERE id = ?',
        [...updates.map((c) => row[c]), row['id']]);
      await txn.rawInsert('INSERT OR IGNORE INTO profile (${cols.join(', ')}) '
          'VALUES (${List.filled(cols.length, '?').join(', ')})',
        cols.map((c) => row[c]).toList());
    });
  }

  static Future<ProfileData?> loadProfile(int accountId) async {
    final db = await _instance;
    final rows = await db.query(
      'profile',
      where: 'id = ?',
      whereArgs: [accountId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ProfileData.fromDbRow(rows.first);
  }

  static Future<List<ProfileData>> loadAllProfiles() async {
    final db = await _instance;
    final rows = await db.query('profile', orderBy: 'is_active DESC, id ASC');
    return rows.map(ProfileData.fromDbRow).toList();
  }

  static Future<ProfileData?> loadActiveProfile() async {
    final db = await _instance;
    final rows = await db.query('profile', where: 'is_active = 1', limit: 1);
    if (rows.isEmpty) return null;
    return ProfileData.fromDbRow(rows.first);
  }

  static Future<void> setActiveAccount(int accountId) async {
    final db = await _instance;
    await db.transaction((txn) async {
      await txn.update('profile', {'is_active': 0});
      await txn.update(
        'profile',
        {'is_active': 1},
        where: 'id = ?',
        whereArgs: [accountId],
      );
    });
  }

  /// Delete *all* records owned by an account, including legacy rows that may
  /// lack working SQLite foreign-key enforcement. Never erase other accounts.
  /// This is a local purge; it cannot delete server-side MAX data.
  static Future<void> deleteAccount(int accountId) async {
    if (accountId <= 0) return;
    final db = await _instance;
    await db.transaction((txn) async {
      // Delete children first, then their parents, for schemas with FK enabled.
      // Never interpolate user-provided table or column names into SQL.
      const scopedTables = <String>[
        'messages',
        'chat_participants',
        'chats_cache',
        'contacts',
        'sync_state',
        'webapp_storage',
        'webapp_biometry',
      ];
      for (final table in scopedTables) {
        await txn.delete(table, where: 'account_id = ?', whereArgs: [accountId]);
      }
      await txn.delete('profile', where: 'id = ?', whereArgs: [accountId]);
      // Fail the transaction rather than reporting a successful incomplete wipe.
      for (final table in scopedTables) {
        final rows = await txn.rawQuery(
          'SELECT COUNT(*) AS n FROM $table WHERE account_id = ?',
          [accountId],
        );
        if (rows.isEmpty || rows.first['n'] != 0) {
          throw StateError('Local account purge incomplete');
        }
      }
    });
    // WAL may retain the previous images of deleted rows. Do not claim this
    // removes snapshots, filesystem backups, or server-held messages.
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {
      logger.w('[db] WAL checkpoint after account removal unavailable');
    }
  }

  static Future<void> setSyncValue(
    int accountId,
    String key,
    String value,
  ) async {
    final db = await _instance;
    await db.insert('sync_state', {
      'account_id': accountId,
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<String?> getSyncValue(int accountId, String key) async {
    final db = await _instance;
    final rows = await db.query(
      'sync_state',
      where: 'account_id = ? AND key = ?',
      whereArgs: [accountId, key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  static Future<Map<String, String>> getAllSyncValues(int accountId) async {
    final db = await _instance;
    final rows = await db.query(
      'sync_state',
      where: 'account_id = ?',
      whereArgs: [accountId],
    );
    return {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
  }

  static Future<void> saveWebAppValue(
    int accountId,
    int botId,
    String key,
    String value,
  ) async {
    final db = await _instance;
    await db.insert('webapp_storage', {
      'account_id': accountId,
      'bot_id': botId,
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<String?> getWebAppValue(
    int accountId,
    int botId,
    String key,
  ) async {
    final db = await _instance;
    final rows = await db.query(
      'webapp_storage',
      where: 'account_id = ? AND bot_id = ? AND key = ?',
      whereArgs: [accountId, botId, key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  static Future<void> removeWebAppValue(
    int accountId,
    int botId,
    String key,
  ) async {
    final db = await _instance;
    await db.delete(
      'webapp_storage',
      where: 'account_id = ? AND bot_id = ? AND key = ?',
      whereArgs: [accountId, botId, key],
    );
  }

  static Future<void> clearWebAppValues(int accountId, int botId) async {
    final db = await _instance;
    await db.delete(
      'webapp_storage',
      where: 'account_id = ? AND bot_id = ?',
      whereArgs: [accountId, botId],
    );
  }

  static Future<int> countWebAppValues(int accountId, int botId) async {
    final db = await _instance;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM webapp_storage '
      'WHERE account_id = ? AND bot_id = ?',
      [accountId, botId],
    );
    if (rows.isEmpty) return 0;
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  static Future<(bool, bool)> getWebAppBiometryAccess(
    int accountId,
    int botId,
  ) async {
    final db = await _instance;
    final rows = await db.query(
      'webapp_biometry',
      where: 'account_id = ? AND bot_id = ?',
      whereArgs: [accountId, botId],
      limit: 1,
    );
    if (rows.isEmpty) return (false, false);
    final row = rows.first;
    return (
      (row['access_requested'] as int? ?? 0) != 0,
      (row['access_granted'] as int? ?? 0) != 0,
    );
  }

  static Future<void> setWebAppBiometryAccess(
    int accountId,
    int botId, {
    required bool requested,
    required bool granted,
  }) async {
    final db = await _instance;
    await db.insert('webapp_biometry', {
      'account_id': accountId,
      'bot_id': botId,
      'access_requested': requested ? 1 : 0,
      'access_granted': granted ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> savePrivacyConfig(
    int accountId,
    String jsonConfig,
  ) async {
    final db = await _instance;
    await db.insert('sync_state', {
      'account_id': accountId,
      'key': 'privacy_config',
      'value': jsonConfig,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<String?> getPrivacyConfig(int accountId) async {
    final db = await _instance;
    final rows = await db.query(
      'sync_state',
      where: 'account_id = ? AND key = ?',
      whereArgs: [accountId, 'privacy_config'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  static Future<void> saveLoginInfo(int accountId, String jsonInfo) async {
    final db = await _instance;
    await db.insert('sync_state', {
      'account_id': accountId,
      'key': SyncKey.loginInfo,
      'value': jsonInfo,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<String?> getLoginInfo(int accountId) async {
    return getSyncValue(accountId, SyncKey.loginInfo);
  }

  static Future<void> close() async {
    final inFlight = _opening;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {
        // Already reported to the database caller; nothing to close.
      }
    }
    await _db?.close();
    _db = null;
    _opening = null;
  }

  // Chats cache

  static Future<void> saveChats(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    try {
      final db = await _instance;
      final cols = rows.first.keys.toList();
      final placeholders = List.filled(cols.length, '?').join(', ');
      final updateCols = cols.where((c) => c != 'id' && c != 'account_id').toList();
      if (updateCols.isEmpty) return;
      final updateSql = 'UPDATE chats_cache SET '
          '${updateCols.map((c) => '$c = ?').join(', ')} '
          'WHERE id = ? AND account_id = ?';
      final insertSql = 'INSERT OR IGNORE INTO chats_cache (${cols.join(', ')}) '
          'VALUES ($placeholders)';
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (final row in rows) {
          batch.rawUpdate(updateSql,
            [...updateCols.map((c) => row[c]), row['id'], row['account_id']]);
          batch.rawInsert(insertSql, cols.map((c) => row[c]).toList());
        }
        await batch.commit(noResult: true);
        for (final row in rows) {
          if (!row.containsKey('participants')) continue;
          if (row['type'] != 'DIALOG') continue;
          final accountId = row['account_id'];
          final chatId = row['id'];
          if (accountId is! int || chatId is! int) continue;
          await txn.delete(
            'chat_participants',
            where: 'account_id = ? AND chat_id = ?',
            whereArgs: [accountId, chatId],
          );
          for (final pid in _participantIdsFromRaw(row['participants'])) {
            await txn.insert('chat_participants', {
              'account_id': accountId,
              'chat_id': chatId,
              'participant_id': pid,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }
      });
    } catch (e) {
      logger.e("Ошибка при сохранении чата: $e");
    }
  }

  static Future<void> repairLastMessageSenders(int accountId) async {
    try {
      final db = await _instance;
      await db.rawUpdate(
        'UPDATE chats_cache SET last_msg_sender = ('
        '  SELECT m.sender_id FROM messages m'
        '  WHERE m.account_id = chats_cache.account_id'
        '    AND m.chat_id = chats_cache.id'
        '    AND m.id = CAST(chats_cache.last_msg_id AS TEXT)'
        ') '
        'WHERE account_id = ? AND last_msg_sender IS NULL '
        'AND last_msg_id IS NOT NULL',
        [accountId],
      );
    } catch (e) {
      logger.w('Не удалось восстановить отправителей последних сообщений: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> loadChat(
    int accountId,
    int chatId,
  ) async {
    final db = await _instance;
    return db.query(
      'chats_cache',
      where: 'account_id = ? AND id = ?',
      whereArgs: [accountId, chatId],
      orderBy: 'last_event_time DESC',
    );
  }

  static bool chatRowIsInList(Map<String, dynamic> row) {
    final value = row['in_list'];
    return value is! int || value != 0;
  }

  static Future<bool> isChatInList(int accountId, int chatId) async {
    final rows = await loadChat(accountId, chatId);
    return rows.isNotEmpty && chatRowIsInList(rows.first);
  }

  static Future<List<Map<String, dynamic>>> loadChats(
    int accountId, {
    bool includeHidden = false,
  }) async {
    final db = await _instance;
    return db.query(
      'chats_cache',
      where: includeHidden
          ? 'account_id = ? AND in_list IN (1, 2)'
          : 'account_id = ? AND in_list = 1',
      whereArgs: [accountId],
      orderBy: 'last_event_time DESC',
    );
  }

  static Future<int> sumUnread(
    int accountId, {
    int? excludeChatId,
    Set<int>? excludeChatIds,
  }) async {
    final db = await _instance;
    final buffer = StringBuffer('account_id = ? AND in_list = 1');
    final args = <Object?>[accountId];
    if (excludeChatId != null) {
      buffer.write(' AND id != ?');
      args.add(excludeChatId);
    }
    if (excludeChatIds != null && excludeChatIds.isNotEmpty) {
      final placeholders = List.filled(excludeChatIds.length, '?').join(', ');
      buffer.write(' AND id NOT IN ($placeholders)');
      args.addAll(excludeChatIds);
    }
    final result = await db.rawQuery(
      'SELECT COALESCE(SUM(unread_count), 0) AS total '
      'FROM chats_cache WHERE $buffer',
      args,
    );
    return (result.first['total'] as int?) ?? 0;
  }

  static Future<int?> findDialogChatByParticipant(
    int accountId,
    int contactId,
  ) async {
    final db = await _instance;
    final rows = await db.rawQuery(
      'SELECT p.chat_id AS id FROM chat_participants p '
      'JOIN chats_cache c ON c.id = p.chat_id AND c.account_id = p.account_id '
      "WHERE p.account_id = ? AND p.participant_id = ? AND c.type = 'DIALOG' "
      'LIMIT 1',
      [accountId, contactId],
    );
    if (rows.isEmpty) return null;
    return rows.first['id'] as int?;
  }

  static Future<List<Map<String, dynamic>>> loadDialogChats(
    int accountId,
  ) async {
    final db = await _instance;
    return db.query(
      'chats_cache',
      where: "account_id = ? AND type = 'DIALOG'",
      whereArgs: [accountId],
    );
  }

  static String _escapeLike(String value) => value
      .replaceAll('\\', '\\\\')
      .replaceAll('%', '\\%')
      .replaceAll('_', '\\_');

  static Future<List<Map<String, dynamic>>> searchContacts(
    int accountId,
    String query, {
    int limit = 30,
  }) async {
    final term = query.trim();
    if (term.isEmpty) return const [];
    final db = await _instance;
    final like = '%${_escapeLike(term)}%';
    return db.query(
      'contacts',
      where:
          'account_id = ? AND '
          "(first_name LIKE ? ESCAPE '\\' OR last_name LIKE ? ESCAPE '\\' "
          "OR CAST(phone AS TEXT) LIKE ? ESCAPE '\\')",
      whereArgs: [accountId, like, like, like],
      orderBy: 'first_name ASC, last_name ASC',
      limit: limit,
    );
  }

  static Future<List<Map<String, dynamic>>> searchChatsByTitle(
    int accountId,
    String query, {
    int limit = 30,
  }) async {
    final term = query.trim();
    if (term.isEmpty) return const [];
    final db = await _instance;
    final like = '%${_escapeLike(term)}%';
    return db.query(
      'chats_cache',
      where: "account_id = ? AND title LIKE ? ESCAPE '\\'",
      whereArgs: [accountId, like],
      orderBy: 'last_event_time DESC',
      limit: limit,
    );
  }

  static Future<List<Map<String, dynamic>>> loadChatsByIds(
    int accountId,
    List<int> ids,
  ) async {
    if (ids.isEmpty) return const [];
    final db = await _instance;
    final placeholders = List.filled(ids.length, '?').join(',');
    return db.query(
      'chats_cache',
      where: 'account_id = ? AND id IN ($placeholders)',
      whereArgs: [accountId, ...ids],
    );
  }

  static Future<void> deleteChat(int chatId, int accountId) async {
    final db = await _instance;
    await db.delete(
      'chats_cache',
      where: 'id = ? AND account_id = ?',
      whereArgs: [chatId, accountId],
    );
  }

  static Future<void> clearChatsCache(int accountId) async {
    final db = await _instance;
    await db.delete(
      'chats_cache',
      where: 'account_id = ?',
      whereArgs: [accountId],
    );
  }

  static Future<void> saveContacts(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    final db = await _instance;
    // All-or-nothing: a partial contact sync must not leave a mixed list.
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(
          'contacts',
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  static Future<List<Map<String, dynamic>>> loadContacts(
    int accountId, {
    bool includeDeleted = false,
  }) async {
    final db = await _instance;
    return db.query(
      'contacts',
      where: includeDeleted
          ? 'account_id = ?'
          : 'account_id = ? AND account_status = 0',
      whereArgs: [accountId],
    );
  }

  static Future<List<int>> loadContactIds(int accountId) async {
    final db = await _instance;
    final rows = await db.query(
      'contacts',
      columns: ['id'],
      where: 'account_id = ?',
      whereArgs: [accountId],
    );
    return [for (final r in rows) r['id'] as int];
  }

  static Future<Map<String, dynamic>?> loadContact(
    int accountId,
    int id,
  ) async {
    final db = await _instance;
    final rows = await db.query(
      'contacts',
      where: 'account_id = ? AND id = ?',
      whereArgs: [accountId, id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  static Future<void> deleteContact(int accountId, int id) async {
    final db = await _instance;
    await db.delete(
      'contacts',
      where: 'account_id = ? AND id = ?',
      whereArgs: [accountId, id],
    );
  }

  /// Preserve local deletion archives when an ordinary history refresh or
  /// push upserts the same message. INSERT OR REPLACE was dangerous here: it
  /// deleted the archived row (including timestamps and retained media) and
  /// then inserted a fresh server copy, silently resurrecting a deletion.
  static Future<void> saveMessages(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    final db = await _instance;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in rows) {
        if (row['id'] == null || row['account_id'] == null) {
          throw const FormatException('Message upsert missing account or id');
        }
        final cols = row.keys.toList();
        final updates = cols.where((c) => c != 'id' && c != 'account_id').toList();
        if (updates.isEmpty) {
          throw const FormatException('Message row lacks update fields');
        }
        final assignments = updates.map((c) {
          if (c == 'deleted') {
            return 'deleted = MAX(deleted, COALESCE(?, deleted))';
          }
          if (c == 'deleted_at' || c == 'archived_media') {
            return '$c = COALESCE($c, ?)';
          }
          // Once archived, a server history refresh must not mutate its
          // original sender/chat/time or privacy-scrubbed content. In
          // particular, it must not restore cleared attachment metadata.
          return '$c = CASE WHEN deleted = 1 THEN $c ELSE ? END';
        }).join(', ');
        // SQLite < 3.24 has no ON CONFLICT DO UPDATE; Android minSdk is 23.
        // UPDATE first, INSERT OR IGNORE second is atomic within this batch
        // transaction and never destroys an existing deleted archive row.
        batch.rawUpdate('UPDATE messages SET $assignments '
            'WHERE id = ? AND account_id = ?',
          [...updates.map((c) => row[c]), row['id'], row['account_id']]);
        batch.rawInsert('INSERT OR IGNORE INTO messages (${cols.join(', ')}) '
            'VALUES (${List.filled(cols.length, '?').join(', ')})',
          cols.map((c) => row[c]).toList());
      }
      await batch.commit(noResult: true);
    });
  }

  static Future<List<Map<String, dynamic>>> loadMessages(
    int accountId,
    int chatId, {
    int? limit,
    int? offset,
    bool onlyVisible = false,
  }) async {
    final db = await _instance;
    return db.query(
      'messages',
      where: onlyVisible
          ? 'account_id = ? AND chat_id = ? AND deleted = 0'
          : 'account_id = ? AND chat_id = ?',
      whereArgs: [accountId, chatId],
      orderBy: 'time DESC',
      limit: limit,
      offset: offset,
    );
  }

  static Future<List<Map<String, dynamic>>> loadMessagesBefore(
    int accountId,
    int chatId, {
    required int beforeTime,
    int limit = 30,
    bool onlyVisible = false,
  }) async {
    final db = await _instance;
    return db.query(
      'messages',
      where: onlyVisible
          ? 'account_id = ? AND chat_id = ? AND deleted = 0 AND time < ?'
          : 'account_id = ? AND chat_id = ? AND time < ?',
      whereArgs: [accountId, chatId, beforeTime],
      orderBy: 'time DESC',
      limit: limit,
    );
  }

  static Future<List<Map<String, dynamic>>> loadMessagesBetween(
    int accountId,
    int chatId, {
    required int afterTime,
    required int beforeTime,
    int limit = 60,
    bool onlyVisible = false,
  }) async {
    final db = await _instance;
    return db.query(
      'messages',
      where: onlyVisible
          ? 'account_id = ? AND chat_id = ? AND deleted = 0 '
                'AND time > ? AND time < ?'
          : 'account_id = ? AND chat_id = ? AND time > ? AND time < ?',
      whereArgs: [accountId, chatId, afterTime, beforeTime],
      orderBy: 'time ASC',
      limit: limit,
    );
  }

  static Future<List<Map<String, dynamic>>> loadMessagesAround(
    int accountId,
    int chatId, {
    required int centerTime,
    int before = 40,
    int after = 20,
    bool onlyVisible = false,
  }) async {
    final db = await _instance;
    final base = onlyVisible
        ? 'account_id = ? AND chat_id = ? AND deleted = 0'
        : 'account_id = ? AND chat_id = ?';
    final older = await db.query(
      'messages',
      where: '$base AND time <= ?',
      whereArgs: [accountId, chatId, centerTime],
      orderBy: 'time DESC',
      limit: before,
    );
    final newer = await db.query(
      'messages',
      where: '$base AND time > ?',
      whereArgs: [accountId, chatId, centerTime],
      orderBy: 'time ASC',
      limit: after,
    );
    return [...newer.reversed, ...older];
  }

  static Future<void> markMessageDeleted(
    int accountId,
    int chatId,
    String messageId, {
    bool keepText = true,
    bool keepMediaMetadata = true,
    List<String> archivedMedia = const [],
  }) async {
    final db = await _instance;
    await db.update(
      'messages',
      {
        'deleted': 1,
        'deleted_at': DateTime.now().millisecondsSinceEpoch,
        'archived_media': jsonEncode(archivedMedia),
        if (!keepText) 'text': null,
        if (!keepText) 'edit_history': null,
        if (!keepMediaMetadata || !keepText) 'payload': null,
      },
      where: 'account_id = ? AND chat_id = ? AND id = ?',
      whereArgs: [accountId, chatId, messageId],
    );
  }

  static Future<void> markMessagesDeleted(
    int accountId,
    int chatId,
    List<String> messageIds,
  ) async {
    if (messageIds.isEmpty) return;
    final db = await _instance;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final id in messageIds) {
        batch.update(
          'messages',
          {'deleted': 1, 'deleted_at': DateTime.now().millisecondsSinceEpoch},
          where: 'account_id = ? AND chat_id = ? AND id = ?',
          whereArgs: [accountId, chatId, id],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Read-only local search over cached text. The LIKE pattern and all filters
  /// are bound parameters; the query never leaves this device. Deliberately no
  /// FTS side index: a second plaintext copy increases the disclosure surface.
  static Future<List<Map<String, dynamic>>> searchCachedMessages(
    int accountId, {
    required String text,
    int? chatId,
    int? senderId,
    int? from,
    int? until,
    bool deletedOnly = false,
    bool editsOnly = false,
    bool searchPreviousEdits = false,
    int limit = 60,
  }) async {
    if (accountId <= 0 || text.trim().isEmpty) return const [];
    final db = await _instance;
    final escaped = text.trim().replaceAll('\\', '\\\\')
        .replaceAll('%', r'\%').replaceAll('_', r'\_');
    final pattern = '%$escaped%';
    final where = <String>['account_id = ?'];
    final args = <Object?>[accountId];
    if (chatId != null) { where.add('chat_id = ?'); args.add(chatId); }
    if (senderId != null) { where.add('sender_id = ?'); args.add(senderId); }
    if (from != null) { where.add('time >= ?'); args.add(from); }
    if (until != null) { where.add('time <= ?'); args.add(until); }
    if (deletedOnly) where.add('deleted = 1');
    if (editsOnly) where.add("edit_history IS NOT NULL AND edit_history != '[]'");
    if (searchPreviousEdits) {
      where.add("(text LIKE ? ESCAPE '\\' OR edit_history LIKE ? ESCAPE '\\')");
      args.addAll([pattern, pattern]);
    } else {
      where.add("text LIKE ? ESCAPE '\\'");
      args.add(pattern);
    }
    return db.query('messages',
      columns: ['id','account_id','chat_id','sender_id','text','time',
        'deleted','deleted_at','edit_history','archived_media'],
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'time DESC, id DESC',
      limit: limit.clamp(1, 100).toInt(),
    );
  }

  /// Server never receives these filters; SQLite resolves all queries locally.
  /// Every query is scoped by the active account to prevent archive leaks.
  static Future<List<Map<String, dynamic>>> loadDeletedArchive(
    int accountId, {
    int? senderId,
    int? chatId,
    String search = '',
    int limit = 100,
    int offset = 0,
  }) async {
    final db = await _instance;
    final where = <String>['account_id = ?', 'deleted = 1'];
    final args = <Object?>[accountId];
    if (senderId != null) {
      where.add('sender_id = ?');
      args.add(senderId);
    }
    if (chatId != null) {
      where.add('chat_id = ?');
      args.add(chatId);
    }
    if (search.trim().isNotEmpty) {
      // Parameterized LIKE; escape SQL wildcard metacharacters for literal search.
      final term = search.trim().replaceAll('\\', r'\\')
          .replaceAll('%', r'\%').replaceAll('_', r'\_');
      where.add("text LIKE ? ESCAPE '\\'");
      args.add('%$term%');
    }
    return db.query('messages',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'COALESCE(deleted_at, time) DESC, time DESC',
      limit: limit.clamp(1, 200).toInt(),
      offset: offset < 0 ? 0 : offset,
    );
  }

  static Future<List<Map<String, dynamic>>> deletedArchiveSenders(
    int accountId, {int limit = 1000}
  ) async {
    final db = await _instance;
    return db.rawQuery('''
      SELECT m.sender_id, COUNT(*) AS message_count,
             MAX(COALESCE(m.deleted_at, m.time)) AS last_deleted_at,
             MAX(NULLIF(TRIM(COALESCE(c.first_name, '') || ' ' ||
               COALESCE(c.last_name, '')), '')) AS sender_name
      FROM messages m LEFT JOIN contacts c
        ON c.id = m.sender_id AND c.account_id = m.account_id
      WHERE m.account_id = ? AND m.deleted = 1
      GROUP BY m.sender_id
      ORDER BY last_deleted_at DESC LIMIT ?
    ''', [accountId, limit.clamp(1, 1000)]);
  }

  static Future<List<Map<String, dynamic>>> deletedArchiveChats(
    int accountId, {int? senderId, int limit = 1000}
  ) async {
    final db = await _instance;
    final senderFilter = senderId != null ? ' AND m.sender_id = ?' : '';
    return db.rawQuery('''
      SELECT m.chat_id, COUNT(*) AS message_count,
             MAX(COALESCE(m.deleted_at, m.time)) AS last_deleted_at,
             MAX(c.title) AS chat_title, MAX(c.type) AS chat_type
      FROM messages m LEFT JOIN chats_cache c
        ON c.id = m.chat_id AND c.account_id = m.account_id
      WHERE m.account_id = ? AND m.deleted = 1$senderFilter
      GROUP BY m.chat_id ORDER BY last_deleted_at DESC LIMIT ?''',
      [accountId, ?senderId, limit.clamp(1, 1000)]);
  }

  /// Erase only the selected archived sender/conversation. Returns relative
  /// vault filenames for post-commit cleanup. Never removes other accounts.
  static Future<List<String>> clearDeletedArchiveScope(
    int accountId, {int? senderId, int? chatId}
  ) async {
    if (senderId == null && chatId == null) {
      throw ArgumentError('A sender or conversation filter is required');
    }
    final db = await _instance;
    final clauses = <String>['account_id = ?', 'deleted = 1'];
    final args = <Object?>[accountId];
    if (senderId != null) {
      clauses.add('sender_id = ?');
      args.add(senderId);
    }
    if (chatId != null) {
      clauses.add('chat_id = ?');
      args.add(chatId);
    }
    final where = clauses.join(' AND ');
    final names = <String>[];
    await db.transaction((txn) async {
      final rows = await txn.query('messages',
        columns: ['archived_media'], where: where, whereArgs: args);
      for (final row in rows) {
        final raw = row['archived_media'];
        if (raw is! String || raw.isEmpty) continue;
        try { names.addAll((jsonDecode(raw) as List).whereType<String>()); }
        catch (_) {}
      }
      await txn.delete('messages', where: where, whereArgs: args);
    });
    return names;
  }

  /// Collect vault references for the active account after archive pruning.
  /// Used only for safe local orphan cleanup, never uploaded or logged.
  static Future<Set<String>> archivedMediaReferences(int accountId) async {
    if (accountId <= 0) throw ArgumentError.value(accountId, 'accountId');
    final db = await _instance;
    final rows = await db.query('messages',
      columns: ['archived_media'],
      where: 'account_id = ? AND deleted = 1 AND archived_media IS NOT NULL',
      whereArgs: [accountId]);
    final references = <String>{};
    for (final row in rows) {
      final raw = row['archived_media'];
      if (raw is! String || raw.isEmpty) continue;
      try { references.addAll((jsonDecode(raw) as List).whereType<String>()); }
      catch (_) { /* Treat damaged references as missing. */ }
    }
    return references;
  }

  static Future<void> clearDeletedArchive(int accountId) async {
    final db = await _instance;
    await db.delete('messages',
      where: 'account_id = ? AND deleted = 1', whereArgs: [accountId]);
  }

  /// Expire archived rows without a fixed 50k scan ceiling. Every pass reads
  /// at most 256 rows and performs a batched deletion in a transaction. The
  /// stable ordering includes id, so equal timestamps do not lose entries.
  /// Returned hash-only filenames are removed from the private vault after
  /// the SQL commit. Even a legacy row without deleted_at expires by time.
  static Future<List<String>> pruneDeletedArchive(int accountId, {
    required int olderThanMilliseconds,
    required int maxEntries,
  }) async {
    if (accountId <= 0) throw ArgumentError.value(accountId, 'accountId');
    final keep = maxEntries.clamp(0, 20000).toInt();
    final db = await _instance;
    final files = <String>[];
    const chunk = 256;

    await db.transaction((txn) async {
      Future<void> removeBatch(List<Map<String, Object?>> rows) async {
        final batch = txn.batch();
        for (final row in rows) {
          final encoded = row['archived_media'];
          if (encoded is String && encoded.isNotEmpty) {
            try {
              files.addAll((jsonDecode(encoded) as List).whereType<String>());
            } catch (_) {
              // A corrupted archive list must not prevent expiry of the row.
            }
          }
          batch.delete('messages',
            where: 'account_id = ? AND id = ? AND deleted = 1',
            whereArgs: [accountId, row['id']]);
        }
        await batch.commit(noResult: true);
      }

      // Phase 1: remove records past retention. Repeat from the beginning
      // rather than OFFSET, since rows disappear after every batch.
      while (true) {
        final rows = await txn.query('messages',
          columns: ['id', 'archived_media'],
          where: 'account_id = ? AND deleted = 1 '
              'AND COALESCE(deleted_at, time) < ?',
          whereArgs: [accountId, olderThanMilliseconds],
          orderBy: 'COALESCE(deleted_at, time) ASC, id ASC',
          limit: chunk);
        if (rows.isEmpty) break;
        await removeBatch(rows);
        if (rows.length < chunk) break;
      }

      // Phase 2: enforce the maximum even when more than 50,000 records
      // exist. The first excess record always sits at offset=keep.
      while (true) {
        final rows = await txn.query('messages',
          columns: ['id', 'archived_media'],
          where: 'account_id = ? AND deleted = 1',
          whereArgs: [accountId],
          orderBy: 'COALESCE(deleted_at, time) DESC, time DESC, id DESC',
          limit: chunk, offset: keep);
        if (rows.isEmpty) break;
        await removeBatch(rows);
        if (rows.length < chunk) break;
      }
    });
    return files;
  }

  static Future<void> clearMessages(int accountId, int chatId) async {
    final db = await _instance;
    await db.delete(
      'messages',
      where: 'account_id = ? AND chat_id = ?',
      whereArgs: [accountId, chatId],
    );
  }

  static Future<List<Map<String, dynamic>>> loadMessagesByIds(
    int accountId,
    int chatId,
    List<String> messageIds,
  ) async {
    if (messageIds.isEmpty) return const [];
    final db = await _instance;
    final placeholders = List.filled(messageIds.length, '?').join(',');
    return db.query(
      'messages',
      where: 'account_id = ? AND chat_id = ? AND id IN ($placeholders)',
      whereArgs: [accountId, chatId, ...messageIds],
    );
  }

  static Future<Map<String, dynamic>?> loadMessage(
    int accountId,
    int chatId,
    String messageId,
  ) async {
    final db = await _instance;
    final rows = await db.query(
      'messages',
      where: 'account_id = ? AND chat_id = ? AND id = ?',
      whereArgs: [accountId, chatId, messageId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  static Future<void> deleteMessage(
    int accountId,
    int chatId,
    String messageId,
  ) async {
    final db = await _instance;
    await db.delete(
      'messages',
      where: 'account_id = ? AND chat_id = ? AND id = ?',
      whereArgs: [accountId, chatId, messageId],
    );
  }

  static Future<List<Map<String, dynamic>>> loadPendingMessages(
    int accountId,
  ) async {
    final db = await _instance;
    return db.query(
      'messages',
      where: 'account_id = ? AND status = ?',
      whereArgs: [accountId, 'pending'],
      orderBy: 'time ASC',
    );
  }
}
