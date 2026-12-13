import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:libenet_nebula/core/storage/nebula_cipher_database.dart';
import 'package:libenet_nebula/core/storage/token_storage.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart' as plain;
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SQLCipher export, preservation and no plaintext fallback', (tester) async {
    expect(NebulaCipherDatabase.enabled, isTrue,
        reason: 'Run with --dart-define=LIBENET_ENABLE_SQLCIPHER=true');
    final directory = await plain.getDatabasesPath();
    final path = join(directory, 'nebula_ci_cipher_fixture.db');
    for (final suffix in ['', '-wal', '-shm', '-journal', '.cipher',
      '.cipher-wal', '.cipher-shm', '.cipher.staging']) {
      final file = File('$path$suffix');
      if (await file.exists()) await file.delete();
    }

    final legacy = await plain.openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('CREATE TABLE fixture (id INTEGER PRIMARY KEY, message TEXT)');
      },
    );
    await legacy.insert('fixture', {'id': 42, 'message': 'migration sentinel'});
    await legacy.close();

    final ready = await NebulaCipherDatabase.prepare(path);
    expect(ready, isNotNull);
    expect(File(ready!.path).existsSync(), isTrue);
    final bytes = await File(ready.path).openRead(0, 16).first;
    expect(String.fromCharCodes(bytes).startsWith('SQLite format 3'), isFalse);

    final encrypted = await cipher.openDatabase(ready.path,
        password: ready.password, singleInstance: false);
    expect((await encrypted.query('fixture')).single['message'], 'migration sentinel');
    await NebulaCipherDatabase.finishMigration(ready, encrypted);
    await encrypted.close();
    expect(await File(path).exists(), isFalse);

    // Key loss must fail closed instead of silently creating empty history.
    await TokenStorage.deleteSecure(ready.keyName);
    await expectLater(NebulaCipherDatabase.prepare(path), throwsStateError);
  });
}
