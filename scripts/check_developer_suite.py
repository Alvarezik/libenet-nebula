#!/usr/bin/env python3
"""Nebula Lab source-level and SQLite contract tests; NOT a Flutter build."""
from pathlib import Path
import sqlite3
import tempfile
import re

ROOT = Path(__file__).resolve().parents[1]
def code(path):
    p = ROOT / path
    assert p.is_file(), f'missing {path}'
    return p.read_text(encoding='utf-8')

settings = code('lib/frontend/screens/profile/settings_tab.dart')
ui = code('lib/frontend/screens/profile/nebula_developer_center.dart')
archive = code('lib/core/privacy/nebula_deleted_archive.dart')
vault = code('lib/core/privacy/nebula_deleted_media_vault.dart')
db = code('lib/core/storage/app_database.dart')
android = code('android/app/src/main/kotlin/app/libenet/nebula/MainActivity.kt')
trace = code('android/app/src/main/kotlin/app/libenet/nebula/NebulaNativeTrace.kt')
swift = code('ios/Runner/AppDelegate.swift')
chat = code('lib/backend/modules/chats.dart')
assert 'Powered by LibeNet' in settings and '_versionSecretTapCount >= 7' in settings
assert 'const NebulaDeveloperCenter()' in settings
assert 'LibeNetSettings.viewDeleted' not in code('lib/frontend/screens/profile/libenet_settings_screen.dart')
assert "text: '$exported\\nANDROID BACKGROUND EVENTS" in ui
assert "NebulaDiagnostics.instance.select(" in ui
assert 'Clipboard.setData' in ui and 'Symbols.power_settings_new' in ui
assert 'NebulaDeletedArchive.onDeleted(' in chat
assert "'deleted_at': DateTime.now().millisecondsSinceEpoch" in db
assert "'archived_media': jsonEncode(archivedMedia)" in db
assert 'version: 25,' in db
assert 'schemaVersion > 25' in code('lib/core/storage/nebula_cipher_database.dart')
assert 'maxEvents = 1500' in code('lib/core/diagnostics/nebula_diagnostics.dart')
assert 'if (!_captureEnabled) return;' in code('lib/core/diagnostics/nebula_diagnostics.dart')
assert 'response.payload' not in code('lib/core/diagnostics/nebula_diagnostics.dart')
assert 'result.success(null)' in android and 'android.os.Process.killProcess' in android
assert 'FkmService::class.java' in android
assert '"fcm_received"' in trace and '"fkm_started"' in trace
assert 'getSharedPreferences' in trace and 'private const val LIMIT = 120' in trace
assert 'excludeVaultFromBackup' in swift and 'excludeVaultFromBackup' in vault
assert 'MediaCache.existingForAccount' in vault
assert 'maxPerFile = 40 * 1024 * 1024' in vault
for media in ("'PHOTO'", "'VIDEO'", "'AUDIO'", "'FILE'"):
    assert media in vault, f'missing archive media type {media}'
assert 'await NebulaDeletedArchive.onDeleted(accountId, chatId, messageId)' in code('lib/core/push/fkm_controller.dart')
assert "case 'REMOVED':" in code('lib/core/push/fkm_controller.dart')
assert 'await _applyLocalDeletion(chatId, msgId);' in code('lib/core/push/fkm_controller.dart')
assert 'await _applyLocalDeletion(chatId, id);' in code('lib/core/push/fkm_controller.dart')
assert 'static final Map<String, Future<bool>> _pending' in archive
assert 'mediaLimitMB' in archive and 'setMediaLimitMB' in archive and 'mediaLimitMB' in ui
assert 'api.disconnect()' in ui and 'FkmController.instance.setEnabled(v)' in ui
print('PASS: hidden entry, local redacted logs, native background journal, FKM and explicit close')

match = re.search(r"static const _messagesSchema = '''(.*?)'''", db, re.S)
assert match, 'messages schema not located'
schema = match.group(1)
assert 'archived_media TEXT' in schema and 'deleted_at INTEGER' in schema

for foreign_keys in (0, 1):
    with tempfile.TemporaryDirectory() as td:
        connection = sqlite3.connect(str(Path(td) / 'archive.db'))
        connection.execute(f'PRAGMA foreign_keys={foreign_keys}')
        connection.execute('CREATE TABLE profile(id INTEGER PRIMARY KEY)')
        connection.execute('CREATE TABLE chats_cache(id INTEGER, account_id INTEGER, PRIMARY KEY(id,account_id))')
        connection.executemany('INSERT INTO profile(id) VALUES (?)', [(1,), (2,)])
        connection.executemany('INSERT INTO chats_cache(id,account_id) VALUES (?,?)', [(5,1),(5,2)])
        old_schema = schema.replace('      deleted_at INTEGER,\n      archived_media TEXT,\n', '')
        connection.execute(old_schema)
        connection.executemany('INSERT INTO messages(id,account_id,chat_id,sender_id,text,time) VALUES(?,?,?,?,?,?)',
            [('same',1,5,42,'first message',100),('same',2,5,42,'second message',100)])
        connection.commit()
        # sqflite upgrade handler executes these statements in one transaction.
        connection.execute('BEGIN IMMEDIATE')
        connection.execute('ALTER TABLE messages ADD COLUMN deleted_at INTEGER')
        connection.execute('ALTER TABLE messages ADD COLUMN archived_media TEXT')
        connection.execute('CREATE INDEX IF NOT EXISTS idx_deleted_archive ON messages(account_id,deleted,deleted_at DESC)')
        connection.execute('UPDATE messages SET deleted=1, deleted_at=1000, archived_media="[]" WHERE account_id=1 AND id="same"')
        connection.commit()
        assert connection.execute('SELECT text,deleted FROM messages WHERE account_id=2').fetchone() == ('second message',0)
        assert connection.execute('SELECT deleted,deleted_at FROM messages WHERE account_id=1').fetchone() == (1,1000)
        connection.execute('DELETE FROM messages WHERE account_id=1 AND deleted=1')
        assert connection.execute('SELECT COUNT(*) FROM messages WHERE account_id=2').fetchone()[0] == 1
        connection.close()
        print(f'PASS: v24→25 archive, cross-account isolation (foreign_keys={foreign_keys})')

print('PASS: structural diagnostics, archive controls and account-safe SQLite schema')
