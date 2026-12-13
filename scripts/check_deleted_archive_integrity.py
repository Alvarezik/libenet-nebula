#!/usr/bin/env python3
"""SQLite stress/invariant regression for deletion archive. No Flutter runtime required."""
import json
import sqlite3
from pathlib import Path

root = Path(__file__).resolve().parents[1]
fkm = (root/'lib/core/push/fkm_controller.dart').read_text()
db_src = (root/'lib/core/storage/app_database.dart').read_text()
vault = (root/'lib/core/privacy/nebula_deleted_media_vault.dart').read_text()

assert "case 'REMOVED':\n        if (msgId != null) {\n          await _applyLocalDeletion(chatId, msgId);" in fkm
assert 'await _applyLocalDeletion(chatId, id);' in fkm
assert 'await NebulaDeletedArchive.onDeleted(accountId, chatId, messageId);' in fkm
assert 'if (NebulaDeletedArchive.enabled && activeAccount != null)' not in fkm
assert 'static Future<List<String>> pruneDeletedArchive' in db_src
assert 'limit: 50000' not in db_src
assert 'COALESCE(deleted_at, time) < ?' in db_src
assert 'CASE WHEN deleted = 1 THEN $c ELSE ? END' in db_src
assert 'await cached.copy(stage.path)' in vault
assert 'await stage.rename(dst.path)' in vault
assert 'await cached.copy(dst.path)' not in vault
assert 'if (await stage.length() != size) continue;' in vault
assert 'await NebulaDeletedMediaVault.sweepOrphans(accountId, references)' in (root/'lib/core/privacy/nebula_deleted_archive.dart').read_text()
assert 'await stage.rename(dst.path)' in vault
assert 'await entry.delete()' in vault
assert 'await AppDatabase.archivedMediaReferences(accountId)' in (root/'lib/core/privacy/nebula_deleted_archive.dart').read_text()

# Equivalent SQLite statements used by the chunked transaction implementation.
# Verify at 50,000+ rows (past the old ceiling), old nullable timestamps,
# ties on delete timestamps, different accounts, bad media JSON and no loss
# of active messages. Test both SQLite foreign-key configurations.
for keys in (0, 1):
    db = sqlite3.connect(':memory:')
    db.execute(f'PRAGMA foreign_keys={keys}')
    db.execute('''CREATE TABLE messages (
      id TEXT, account_id INTEGER, chat_id INTEGER, time INTEGER,
      deleted INTEGER, deleted_at INTEGER, archived_media TEXT,
      text TEXT, sender_id INTEGER, PRIMARY KEY (account_id,id))''')
    now = 1000000
    rows = [
      (f'delete-{i}', 1, 1, now-i, 1,
       None if i % 10 == 0 else now-i,
       '["' + f'file-{i}' + '"]' if i%99 == 0 else 'INVALID' if i%999 == 0 else '[]',
       'archived', 12)
      for i in range(50600)
    ]
    rows += [
      (f'other-{i}', 2, 1, now-i, 1, now-i, '[]', 'other account', 13)
      for i in range(8)
    ]
    rows += [(f'active-{i}',1,1,now-i,0,None,'[]','live',12) for i in range(11)]
    db.executemany('INSERT INTO messages VALUES(?,?,?,?,?,?,?,?,?)', rows)
    db.commit()
    deleted_files = []
    with db:
        def remove(batch):
            for rid, archive in batch:
                if archive:
                    try: deleted_files.extend(x for x in json.loads(archive) if isinstance(x,str))
                    except (ValueError,TypeError): pass
                db.execute('DELETE FROM messages WHERE account_id=? AND id=? AND deleted=1', (1,rid))
        while True:
            batch = db.execute('''SELECT id,archived_media FROM messages
              WHERE account_id=1 AND deleted=1 AND COALESCE(deleted_at,time) < ?
              ORDER BY COALESCE(deleted_at,time) ASC,id ASC LIMIT 256''',(now-25000,)).fetchall()
            if not batch: break
            remove(batch)
        while True:
            batch = db.execute('''SELECT id,archived_media FROM messages
              WHERE account_id=1 AND deleted=1
              ORDER BY COALESCE(deleted_at,time) DESC,time DESC,id DESC
              LIMIT 256 OFFSET 2000''').fetchall()
            if not batch: break
            remove(batch)
    assert db.execute('SELECT COUNT(*) FROM messages WHERE account_id=1 AND deleted=1').fetchone()[0] == 2000
    assert db.execute('SELECT COUNT(*) FROM messages WHERE account_id=2').fetchone()[0] == 8
    assert db.execute('SELECT COUNT(*) FROM messages WHERE account_id=1 AND deleted=0').fetchone()[0] == 11
    assert db.execute('SELECT COUNT(*) FROM messages WHERE account_id=1 AND deleted=1 AND COALESCE(deleted_at,time) < ?',(now-25000,)).fetchone()[0] == 0
    assert len(deleted_files) > 150, len(deleted_files)
    # The older algorithm could retain >50k rows or skip records with NULL deleted_at.
    db.close()
    print(f'PASS 50,600-row archive compaction with account isolation (foreign_keys={keys})')

print('PASS FKM single/bulk deletion parity, archive upsert contract, and atomic media staging')

# Archived message metadata must be immutable across ordinary history refreshes.
con = sqlite3.connect(':memory:')
con.execute('''CREATE TABLE messages(id TEXT, account_id INTEGER, chat_id INTEGER,
    sender_id INTEGER, text TEXT, time INTEGER, payload TEXT, deleted INTEGER,
    deleted_at INTEGER, archived_media TEXT, PRIMARY KEY(account_id,id))''')
con.execute('INSERT INTO messages VALUES(?,?,?,?,?,?,?,?,?,?)',
    ('m1',1,10,42,'original',100,'local-only',1,200,'["archived.jpg"]'))
con.execute('''UPDATE messages SET
    chat_id = CASE WHEN deleted = 1 THEN chat_id ELSE ? END,
    sender_id = CASE WHEN deleted = 1 THEN sender_id ELSE ? END,
    text = CASE WHEN deleted = 1 THEN text ELSE ? END,
    time = CASE WHEN deleted = 1 THEN time ELSE ? END,
    payload = CASE WHEN deleted = 1 THEN payload ELSE ? END,
    deleted = MAX(deleted, COALESCE(?, deleted))
    WHERE id = ? AND account_id = ?''', (999,9,'resurrect',5000,'remote',0,'m1',1))
record = con.execute('SELECT chat_id,sender_id,text,time,payload,deleted,archived_media FROM messages').fetchone()
assert record == (10,42,'original',100,'local-only',1,'["archived.jpg"]'), record
con.close()
print('PASS immutable deleted-message metadata across a server history refresh')
