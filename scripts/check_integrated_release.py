#!/usr/bin/env python3
"""Structural release gate for the integrated source snapshot.

This is NOT a Dart compiler, SQLCipher runtime check, or MAX integration test.
"""
from pathlib import Path
import sqlite3
import tempfile
import sys

ROOT = Path(__file__).resolve().parents[1]

def check(path: str, *markers: str) -> None:
    source = (ROOT / path).read_text()
    for marker in markers:
        assert marker in source, f'{path}: expected marker {marker!r}'
    print('PASS:', path)

check('pubspec.yaml', 'sqflite_sqlcipher: 3.4.1', 'integration_test:')
check('lib/core/storage/nebula_cipher_database.dart',
      'LIBENET_ENABLE_SQLCIPHER', 'Random.secure()', 'TokenStorage.writeSecure',
      "SELECT sqlcipher_export('encrypted')", 'PRAGMA cipher_integrity_check',
      'PRAGMA foreign_key_check', 'Plaintext database failed integrity check',
      'Database key unavailable', 'Database row count mismatch',
      'await stage.rename(encrypted.path)', 'finishMigration')
check('lib/core/storage/app_database.dart',
      'NebulaCipherDatabase.prepare(target)',
      'NebulaCipherDatabase.finishMigration(cipherLocation, db)',
      'NebulaCipherDatabase.encryptedPath(legacyPath)',
      'cipher.openDatabase(', 'databaseFactory = databaseFactoryFfi')
check('android/app/proguard-rules.pro', '-keep class net.sqlcipher.**')
check('test/nebula_ice_policy_test.dart', 'containsTurn', 'relay')
check('lib/core/calls/call_session.dart', "'iceTransportPolicy': NebulaIcePolicy.mode(relayOnly)",
      "if (relayOnly && !NebulaIcePolicy.containsTurn(ice))")
check('lib/core/privacy/media_url_policy.dart', "uri.scheme != 'https'", 'InternetAddress.tryParse', '.local')
check('lib/frontend/screens/profile/nebula_trust_center_screen.dart',
      'SQLCipher', 'Сервер MAX', 'Цифровой ID', 'relayOnlyCalls')
check('lib/frontend/screens/profile/libenet_settings_screen.dart',
      'NebulaTrustCenterScreen', "label: 'Звонки: только TURN-реле'")
check('.github/workflows/verify.yml', 'android-sqlcipher-device',
      'reactivecircus/android-emulator-runner@v2',
      'LIBENET_ENABLE_SQLCIPHER=true')
check('integration_test/nebula_sqlcipher_device_test.dart',
      'migration sentinel', 'throwsStateError')

# Demonstrate why WAL-aware migration is necessary. Python sqlite3 is only
# testing SQLite journaling behavior, NOT SQLCipher conversion in Flutter.
with tempfile.TemporaryDirectory() as td:
    path = str(Path(td) / 'source.db')
    db = sqlite3.connect(path)
    db.execute('pragma journal_mode=WAL')
    db.execute('create table messages (id integer primary key, body text)')
    db.execute("insert into messages values (1,'private message')")
    db.commit()
    rows = db.execute('select count(*) from messages').fetchone()[0]
    assert rows == 1
    db.execute('pragma wal_checkpoint(TRUNCATE)')
    db.close()
    db2 = sqlite3.connect(path)
    assert db2.execute('select body from messages').fetchone()[0] == 'private message'
    assert db2.execute('pragma integrity_check').fetchone()[0] == 'ok'
    db2.close()
    print('PASS: Python SQLite WAL checkpoint smoke (NOT a SQLCipher test)')

print('PASS: integrated source contract; mobile toolchain/device test still required')
