#!/usr/bin/env python3
"""Exercise Nebula's actual SQLite CREATE TABLE statements with sqlite3.

The account DELETE sequence is parsed from Dart, then run against 2 accounts.
This is a SQL behavior test, not Flutter/Cargo compilation or device QA.
"""
from pathlib import Path
import re
import sqlite3
import tempfile

ROOT = Path(__file__).resolve().parents[1]
source = (ROOT / 'lib/core/storage/app_database.dart').read_text()
profile_match = re.search(r"await db\.execute\('''\s*(CREATE TABLE profile \(.*?)\s*'''\);", source, re.S)
assert profile_match, 'Cannot find actual profile schema'
profile_schema = profile_match.group(1)
tables = ['sync_state','chats_cache','contacts','messages','chat_participants','webapp_storage','webapp_biometry']
schemas={}
for table in tables:
    if table == 'contacts':
        contact_schema = (ROOT / 'lib/core/storage/contacts_schema.dart').read_text()
        m = re.search(r"static const createSql = '''(.*?)'''", contact_schema, re.S)
        assert m, 'Cannot extract standalone contacts schema'
        schemas[table] = m.group(1)
        continue
    m = re.search(rf"static const _{table if table != 'chats_cache' else 'chatsCache'}Schema = '''(.*?)'''", source, re.S)
    if not m:
        # Resolve the project's camelCase schema names rather than inventing SQL.
        camel = {'sync_state': 'syncState', 'chats_cache': 'chatsCache',
                 'contacts': 'contacts', 'messages': 'messages',
                 'chat_participants': 'chatParticipants',
                 'webapp_storage': 'webAppStorage', 'webapp_biometry': 'webAppBiometry'}[table]
        m = re.search(rf"static const _{camel}Schema = '''(.*?)'''", source, re.S)
    assert m, f'Cannot extract schema for {table}'
    schemas[table]=m.group(1)

purge_match = re.search(r'const scopedTables = <String>\[(.*?)\];', source, re.S)
assert purge_match
purge_order = re.findall(r"'([a-z_]+)'", purge_match.group(1))
assert set(purge_order) == set(tables), (purge_order, tables)

for fk in [0, 1]:
    with tempfile.TemporaryDirectory() as d:
        p=Path(d)/'nebula.db'
        db=sqlite3.connect(p)
        db.execute(f'PRAGMA foreign_keys = {fk}')
        db.execute('PRAGMA secure_delete = ON')
        db.execute('PRAGMA journal_mode = WAL')
        db.execute(profile_schema)
        for table in tables:
            db.execute(schemas[table])
        for account in (42,420):
            db.execute('INSERT INTO profile (id,first_name,phone) VALUES (?,?,?)',
                       (account, f'Name {account}', 12345))
            db.execute('INSERT INTO chats_cache (id,account_id,type,cached_at) VALUES (?,?,?,?)',
                       (1,account,'DIALOG',1))
            db.execute('INSERT INTO messages (id,account_id,chat_id,sender_id,time,text) VALUES (?,?,?,?,?,?)',
                       (f'msg-{account}',account,1,account,1,'secret'))
            db.execute('INSERT INTO chat_participants (account_id,chat_id,participant_id) VALUES (?,?,?)',
                       (account,1,55))
            db.execute('INSERT INTO sync_state (account_id,key,value) VALUES (?,?,?)',
                       (account,'state','secret'))
            db.execute('INSERT INTO contacts (id,account_id,first_name,phone) VALUES (?,?,?,?)',
                       (account,account,'friend',111))
            db.execute('INSERT INTO webapp_storage (account_id,bot_id,key,value) VALUES (?,?,?,?)',
                       (account,1,'k','secret'))
            db.execute('INSERT INTO webapp_biometry (account_id,bot_id) VALUES (?,?)',
                       (account,1))
        db.commit()
        with db:
            for table in purge_order:
                db.execute(f'DELETE FROM {table} WHERE account_id=?',(42,))
            db.execute('DELETE FROM profile WHERE id=?',(42,))
            for table in tables:
                assert db.execute(f'SELECT COUNT(*) FROM {table} WHERE account_id=?',(42,)).fetchone()[0] == 0
        for table in tables:
            assert db.execute(f'SELECT COUNT(*) FROM {table} WHERE account_id=?',(420,)).fetchone()[0] == 1,table
        assert db.execute('SELECT COUNT(*) FROM profile WHERE id=?',(420,)).fetchone()[0]==1
        assert db.execute('SELECT COUNT(*) FROM profile WHERE id=?',(42,)).fetchone()[0]==0
        db.execute('PRAGMA wal_checkpoint(TRUNCATE)')
        db.close()
    print(f'PASS SQLite: account purge isolates records with foreign_keys={fk}')

store=(ROOT/'lib/core/storage/per_chat_json_store.dart').read_text()
assert 'Future<void> clearAccount(int accountId)' in store
assert '_pendingPersistence' in store
assert "key.startsWith(prefix)" in store
acct=(ROOT/'lib/backend/modules/account.dart').read_text()
for step in ('DraftStore.instance.clearAccount', 'ArchivedChatsStore.instance.clearAccount',
             'ChatEncryptionStore.instance.clearKeysForAccount',
             'ChatWallpaperStore.instance.clearAccount',
             'WebAppStorage.clearSecretsForAccount', 'TokenStorage.deleteAccount',
             'CloudStorageModule.clearLocalCacheForAccount',
             "TokenStorage.deleteSecure('digital_id_biometry_token_$accountId')"):
    assert step in acct, f'Missing account purge step {step}'
print('PASS source: local drafts, wallpaper, chat keys, webapp secrets and auth tokens purged')

swift=(ROOT/'ios/Runner/AppDelegate.swift').read_text()
assert 'fileURL.path.contains("/Application Support/")' in swift
assert 'try parent.setResourceValues(attributes)' in swift
print('PASS iOS: new database directory excluded (future -wal/-shm included)')
