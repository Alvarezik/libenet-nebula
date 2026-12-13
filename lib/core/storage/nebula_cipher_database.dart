import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:libenet_nebula/core/storage/token_storage.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;

/// Experimental Android/iOS SQLCipher conversion. It is intentionally opt-in
/// until real-device and process-death tests have passed. Desktop is unchanged.
///
/// There is deliberately NO plaintext fallback if an encrypted database or a
/// key-loss state is detected. Do not log paths, keys or SQL parameters.
abstract final class NebulaCipherDatabase {
  static const enabled = bool.fromEnvironment(
    'LIBENET_ENABLE_SQLCIPHER',
    defaultValue: false,
  );

  static String encryptedPath(String plaintextPath) => '$plaintextPath.cipher';

  static String _secureKeyName(String path) =>
      'nebula_sqlcipher_v1_${sha256.convert(utf8.encode(path))}';

  static Future<CipherLocation?> prepare(String plaintextPath) async {
    if (!Platform.isAndroid && !Platform.isIOS) return null;
    final encrypted = File(encryptedPath(plaintextPath));
    final stage = File('${encrypted.path}.staging');
    final plain = File(plaintextPath);

    if (!enabled) {
      if (await encrypted.exists()) {
        throw StateError('Encrypted database exists; SQLCipher must remain enabled');
      }
      return null;
    }

    final name = _secureKeyName(plaintextPath);
    final secured = await TokenStorage.readSecure(name);
    final isFreshInstall = secured?.startsWith('new:') ?? false;
    var key = secured == null ? null : secured.substring(secured.indexOf(':') + 1);
    if (await encrypted.exists()) {
      if (key == null) {
        throw StateError('Database key unavailable; existing data must not be reset');
      }
      await _verify(encrypted.path, key);
      return CipherLocation(encrypted.path, key, legacy: plaintextPath, keyName: name);
    }

    if (key != null && !isFreshInstall && !await plain.exists()) {
      // A key without its database can indicate an interrupted restore or a
      // partially deleted database. Do not create a new empty database.
      throw StateError('Database key exists without database; recovery required');
    }
    if (key == null) {
      key = _newKey();
      // Single atomic value records both secret and new-install state.
      await TokenStorage.writeSecure(name,
          '${await plain.exists() ? 'migration' : 'new'}:$key');
    }
    if (await plain.exists()) {
      // The stage is disposable ONLY while the original plaintext source is
      // still present. A crash after final rename is handled above.
      await _removeWithSidecars(stage.path);
      await _exportPlaintext(plaintextPath, stage.path, key);
      await _verify(stage.path, key, sourcePath: plaintextPath);
      // No live journal may be left behind when the DB file is renamed.
      // If the driver still has nonempty WAL/journal data, preserve the
      // original and fail rather than risk dropping last committed writes.
      for (final suffix in ['-wal', '-journal']) {
        final sidecar = File('${stage.path}$suffix');
        if (await sidecar.exists() && await sidecar.length() > 0) {
          throw StateError('Staged SQLCipher journal was not checkpointed');
        }
      }
      // A verified, closed staging database is atomically promoted in the
      // same directory. The old database remains for the next gate.
      await stage.rename(encrypted.path);
      return CipherLocation(encrypted.path, key, legacy: plaintextPath, keyName: name);
    }
    // New installation: the first open creates a keyed database directly.
    return CipherLocation(encrypted.path, key, keyName: name);
  }

  static String _newKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String _sqlString(String value) => "'${value.replaceAll("'", "''")}'";

  static Future<void> _exportPlaintext(
    String sourcePath,
    String destinationPath,
    String key,
  ) async {
    final source = await cipher.openDatabase(sourcePath, singleInstance: false);
    var attached = false;
    try {
      // Checkpoint before export, so the latest committed messages in WAL
      // belong to the source we compare against.
      final integrity = await source.rawQuery('PRAGMA integrity_check');
      if (integrity.isEmpty || integrity.first.values.first != 'ok') {
        throw StateError('Plaintext database failed integrity check');
      }
      await source.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      final version = await source.rawQuery('PRAGMA user_version');
      final schemaVersion = version.first.values.first as int;
      if (schemaVersion < 1 || schemaVersion > 25) {
        throw StateError('Unexpected database schema version');
      }
      await source.execute(
        'ATTACH DATABASE ${_sqlString(destinationPath)} AS encrypted '
        'KEY ${_sqlString(key)}',
      );
      attached = true;
      await source.rawQuery("SELECT sqlcipher_export('encrypted')");
      await source.execute('PRAGMA encrypted.user_version = $schemaVersion');
      await source.execute('DETACH DATABASE encrypted');
      attached = false;
    } finally {
      if (attached) {
        try {
          await source.execute('DETACH DATABASE encrypted');
        } catch (_) {
          // Preserve the original and let the next attempt discard staging.
        }
      }
      await source.close();
    }
  }

  static Future<Map<String, int>> _counts(cipher.Database db) async {
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' "
      "AND name NOT LIKE 'sqlite_%' ORDER BY name",
    );
    final result = <String, int>{};
    for (final table in tables) {
      final name = table['name'] as String;
      final rows = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM "${name.replaceAll('"', '""')}"',
      );
      result[name] = rows.single['n'] as int;
    }
    return result;
  }

  static Future<void> _verify(
    String encryptedPath,
    String key, {
    String? sourcePath,
  }) async {
    final encrypted = await cipher.openDatabase(
      encryptedPath,
      password: key,
      singleInstance: false,
    );
    try {
      final cipherResult = await encrypted.rawQuery('PRAGMA cipher_integrity_check');
      if (cipherResult.isEmpty || cipherResult.first.values.first != 'ok') {
        throw StateError('Cipher integrity check failed');
      }
      final foreignKeys = await encrypted.rawQuery('PRAGMA foreign_key_check');
      if (foreignKeys.isNotEmpty) throw StateError('Encrypted foreign-key check failed');
      if (sourcePath != null) {
        final source = await cipher.openDatabase(sourcePath, singleInstance: false);
        try {
          final oldCounts = await _counts(source);
          final newCounts = await _counts(encrypted);
          if (oldCounts.length != newCounts.length ||
              oldCounts.keys.any((key) => oldCounts[key] != newCounts[key])) {
            throw StateError('Database row count mismatch');
          }
        } finally {
          await source.close();
        }
      }
      await encrypted.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    } finally {
      await encrypted.close();
    }
  }

  /// Only called after the promoted encrypted DB has opened successfully.
  /// Original plaintext cannot be reliably wiped from flash hardware; the
  /// operating-system backup and cache policies remain important.
  static Future<void> finishMigration(
    CipherLocation location,
    cipher.Database openedDatabase,
  ) async {
    final result = await openedDatabase.rawQuery('PRAGMA cipher_integrity_check');
    if (result.isEmpty || result.first.values.first != 'ok') {
      throw StateError('Opened encrypted database failed integrity check');
    }
    final legacy = location.legacy;
    if (legacy != null) await _removeWithSidecars(legacy);
    // Distinguish a committed database from interrupted first creation.
    await TokenStorage.writeSecure(
      location.keyName,
      'ready:${location.password}',
    );
  }

  static Future<void> _removeWithSidecars(String path) async {
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final file = File('$path$suffix');
      if (await file.exists()) await file.delete();
    }
  }
}

class CipherLocation {
  final String path;
  final String password;
  final String? legacy;
  final String keyName;
  const CipherLocation(this.path, this.password, {this.legacy, required this.keyName});
}
