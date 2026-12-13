#!/usr/bin/env python3
"""Local SQLite integration + source contracts. Not a Flutter runtime test."""
from pathlib import Path
import sqlite3
import re

ROOT = Path(__file__).resolve().parents[1]
def source(path):
    result = (ROOT/path).read_text(encoding='utf-8')
    assert result, path
    return result

archive = source('lib/core/privacy/nebula_deleted_archive.dart')
bubble = source('lib/frontend/widgets/nebula_deleted_message_tile.dart')
explorer = source('lib/frontend/screens/profile/nebula_deleted_archive_explorer.dart')
center = source('lib/frontend/screens/profile/nebula_developer_center.dart')
message = source('lib/frontend/widgets/message_bubble.dart')
db = source('lib/core/storage/app_database.dart')
model = source('lib/backend/modules/messages.dart')
chat = source('lib/frontend/screens/chats/chat_screen.dart')

for setting in ('showInline', 'inlineStyle', 'inlineOpacity', 'showBadge', 'showDeletedTime'):
    assert setting in archive and setting in center and setting in bubble, setting
for mode in ('glass', 'muted', 'compact'):
    assert mode in archive and mode in center, mode
    if mode != 'glass': assert mode in bubble, mode
assert 'if (message.deleted)' in message and 'NebulaDeletedMessageTile(' in message
assert 'NebulaDeletedMediaVault.resolve' in bubble
assert 'CachedNetworkImage' not in bubble and 'http' not in bubble.lower()
assert 'TokenStorage.getActiveAccountId()' in explorer
assert 'offset: _rows.length' in explorer and 'ListView.builder' in explorer
assert 'AppDatabase.deletedArchiveSenders' in explorer
assert 'AppDatabase.deletedArchiveChats' in explorer
assert 'INSERT OR IGNORE INTO messages' in db and 'batch.rawUpdate' in db
assert 'ON CONFLICT(id, account_id) DO UPDATE' not in db
assert 'whereArgs: args' in db and "'account_id = ?', 'deleted = 1'" in db
assert 'sender_id = ?' in db and 'chat_id = ?' in db
assert 'senderNameOverride ?? ContactCache.get(message.senderId)' in message
assert 'await AppDatabase.loadMessage(' in chat and 'unawaited(_refreshDeletedMessageSnapshot(original))' in chat
assert 'disabled = true' not in bubble  # No unrelated network lockdown.
assert 'NebulaDeletedArchiveExplorer(' in center
assert 'AccountDataScope.activeAccount' in bubble and 'AccountDataScope.activeAccount' in explorer
assert 'message.isControl || message.deleted || isChannel' in chat

schema = re.search(r"static const _messagesSchema = '''(.*?)'''", db, re.S).group(1)
sender_sql = re.search(r"static Future<List<Map<String, dynamic>>> deletedArchiveSenders\(.*?db.rawQuery\('''(.*?)'''", db, re.S).group(1)
chat_sql_prefix = re.search(r"static Future<List<Map<String, dynamic>>> deletedArchiveChats\(.*?db.rawQuery\('''(.*?)'''", db, re.S).group(1)
chat_sql_suffix = ' GROUP BY m.chat_id ORDER BY last_deleted_at DESC LIMIT ?'

for foreign_keys in (0, 1):
    con = sqlite3.connect(':memory:')
    con.execute(f'PRAGMA foreign_keys = {foreign_keys}')
    con.execute('CREATE TABLE profile(id INTEGER PRIMARY KEY)')
    con.executemany('INSERT INTO profile(id) VALUES(?)', [(1,), (2,)])
    con.execute('CREATE TABLE chats_cache (id INTEGER, account_id INTEGER, title TEXT, type TEXT, PRIMARY KEY(id, account_id))')
    con.execute('CREATE TABLE contacts (id INTEGER, account_id INTEGER, first_name TEXT, last_name TEXT, PRIMARY KEY(id, account_id))')
    con.execute(schema)
    con.executemany('INSERT INTO chats_cache VALUES(?,?,?,?)',
        [(10,1,'Семья','CHAT'),(20,1,'Личные','DIALOG'),(10,2,'Другой аккаунт','CHAT')])
    con.executemany('INSERT INTO contacts VALUES(?,?,?,?)',
        [(42,1,'Ира','С.'),(43,1,'Вася','С.'),(42,2,'Не Ира','Н.')])
    rows = [
        ('one',1,10,42,'hello',100,1,210),
        ('two',1,10,43,'private',101,1,211),
        ('three',1,20,42,'call',102,1,212),
        ('four',1,20,42,'not deleted',103,0,None),
        ('one',2,10,42,'other-account-secret',104,1,213),
    ]
    con.executemany('INSERT INTO messages(id,account_id,chat_id,sender_id,text,time,deleted,deleted_at) VALUES(?,?,?,?,?,?,?,?)',rows)
    groups = con.execute(sender_sql,(1,300)).fetchall()
    assert len(groups) == 2, groups
    assert set((r[0],r[1]) for r in groups) == {(42,2),(43,1)}, groups
    assert [r for r in groups if r[0]==42][0][3] == 'Ира С.'
    chats = con.execute(chat_sql_prefix + chat_sql_suffix,(1,300)).fetchall()
    assert set((r[0],r[1]) for r in chats) == {(10,2),(20,1)}
    chats42 = con.execute(chat_sql_prefix+' AND m.sender_id = ?'+chat_sql_suffix,(1,42,300)).fetchall()
    assert set((r[0],r[1]) for r in chats42) == {(10,1),(20,1)}
    assert con.execute('SELECT COUNT(*) FROM messages WHERE account_id = ? AND deleted = 1 AND sender_id = ?',(1,42)).fetchone()[0] == 2
    # Text-search parameters must be literals: wildcard escape prevents unintended matching.
    search='hello%_'
    term=search.replace('\\','\\\\').replace('%','\\%').replace('_','\\_')
    assert con.execute("SELECT COUNT(*) FROM messages WHERE account_id = ? AND deleted = 1 AND text LIKE ? ESCAPE '\\'", (1,'%'+term+'%')).fetchone()[0] == 0
    assert con.execute('SELECT text FROM messages WHERE account_id = 2 AND deleted = 1').fetchone() == ('other-account-secret',)
    # Preserve archived text, media and deletion status during history upsert.
    # Legacy-safe UPDATE + INSERT OR IGNORE: works on pre-3.24 SQLite.
    incoming = ('one', 1, 10, 42, 'server replacement', 999, 0)
    con.execute('UPDATE messages SET archived_media=?,deleted_at=? WHERE id=? AND account_id=?', ('[\"vault.jpg\"]', 210, 'one', 1))
    con.execute('''
      UPDATE messages SET
        chat_id=?, sender_id=?,
        text=CASE WHEN deleted=1 THEN text ELSE ? END,
        time=?, deleted=MAX(deleted, COALESCE(?, deleted))
      WHERE id=? AND account_id=?
    ''', (10,42,'server replacement',999,0,'one',1))
    con.execute('''
      INSERT OR IGNORE INTO messages (id, account_id, chat_id, sender_id, text, time, deleted)
      VALUES (?, ?, ?, ?, ?, ?, ?)
    ''', incoming)
    updated = con.execute('SELECT text, deleted, deleted_at, archived_media FROM messages WHERE id=? AND account_id=?', ('one',1)).fetchone()
    assert updated == ('hello',1,210,'[\"vault.jpg\"]'), updated
    # Scope erasure in one account must not erase another user's archive.
    con.execute('DELETE FROM messages WHERE account_id=? AND deleted=1 AND sender_id=?',(1,42))
    assert con.execute('SELECT COUNT(*) FROM messages WHERE account_id=1 AND deleted=1').fetchone()[0] == 1
    assert con.execute('SELECT text FROM messages WHERE account_id=2 AND deleted=1').fetchone()[0] == 'other-account-secret'
    con.close()
    print(f'PASS SQLite archive sender/chat aggregation & account isolation (foreign_keys={foreign_keys})')

print('PASS deleted bubble, preferences, vault-only media, explorer and event refresh source contracts')
