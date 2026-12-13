#!/usr/bin/env python3
"""Exercise the real Dart SQL schema and v24 migration with SQLite.

This validates SQLite behavior, NOT the Dart/sqflite runtime or an APK.
"""
from pathlib import Path
import re
import sqlite3
import tempfile

ROOT = Path(__file__).resolve().parents[1]
code = (ROOT / "lib/core/storage/contacts_schema.dart").read_text()
app = (ROOT / "lib/core/storage/app_database.dart").read_text()
legacy = (ROOT / "test/fixtures/contacts_v23.sql").read_text()

schema_match = re.search(r"static const createSql = '''(.*?)'''", code, re.S)
copy_match = re.search(r"await db\.execute\('''(\s*INSERT INTO contacts_v24_migrating.*?)'''\);", code, re.S)
assert schema_match and copy_match, "Could not extract actual Dart SQL"
new_schema, copy_sql = schema_match.group(1), copy_match.group(1)
assert "PRIMARY KEY (account_id, id)" in new_schema
assert "await ContactsSchema.migrateV24(db)" in app
assert "version: 25," in app  # v24 contact migration remains intact
session = (ROOT / "lib/backend/modules/account.dart").read_text()
contacts = (ROOT / "lib/backend/modules/contacts.dart").read_text()
assert "ContactsModule.clearBlockedCache();" not in session
assert session.count("ContactsModule.clearSessionCaches();") >= 4
assert "_photosHead.clear();" in contacts
assert "await db.transaction((txn) async" in app[app.index("static Future<void> saveContacts"):app.index("static Future<List<Map<String, dynamic>>> loadContacts")]

# Use the same SQL in Python as the Dart migration. Each step runs within an
# atomic transaction, just as sqflite's onUpgrade does.
def migrate(db, fail_step=None):
    sql = new_schema.replace("CREATE TABLE contacts (", "CREATE TABLE contacts_v24_migrating (")
    db.execute("BEGIN IMMEDIATE")  # DDL must begin inside the version-upgrade transaction.
    try:
        db.execute(sql)
        if fail_step == "after_create":
            raise RuntimeError("simulated interruption")
        db.execute(copy_sql)
        old_n = db.execute("SELECT COUNT(*) FROM contacts").fetchone()[0]
        new_n = db.execute("SELECT COUNT(*) FROM contacts_v24_migrating").fetchone()[0]
        assert old_n == new_n, "migration lost rows"
        if fail_step == "after_copy":
            raise RuntimeError("simulated interruption")
        db.execute("DROP TABLE contacts")
        if fail_step == "after_drop":
            raise RuntimeError("simulated interruption")
        db.execute("ALTER TABLE contacts_v24_migrating RENAME TO contacts")
        db.execute("CREATE INDEX IF NOT EXISTS idx_contacts_account ON contacts(account_id)")
        db.commit()
    except BaseException:
        db.rollback()
        raise


def setup(db):
    db.execute("CREATE TABLE profile (id INTEGER PRIMARY KEY)")
    db.executemany("INSERT INTO profile(id) VALUES (?)", [(1,), (2,)])
    db.executescript(legacy)
    db.execute("INSERT INTO contacts (id, account_id, first_name, phone) VALUES (10,1,'First',111)")
    db.execute("INSERT INTO contacts (id, account_id, first_name, phone) VALUES (20,2,'Second',222)")
    db.commit()

for fk in (False, True):
    with tempfile.TemporaryDirectory() as d:
        db = sqlite3.connect(Path(d) / "test.db")
        setup(db)
        db.execute(f"PRAGMA foreign_keys = {int(fk)}")
        migrate(db)
        # Two accounts may now contain different names for the same ID.
        db.execute("INSERT OR REPLACE INTO contacts (id,account_id,first_name,phone) VALUES (10,2,'Shared',333)")
        db.execute("INSERT OR REPLACE INTO contacts (id,account_id,first_name,phone) VALUES (10,2,'Shared New',444)")
        db.commit()
        rows = db.execute("SELECT account_id,id,first_name FROM contacts ORDER BY account_id,id").fetchall()
        assert rows == [(1, 10, "First"), (2, 10, "Shared New"), (2, 20, "Second")], rows
        assert db.execute("PRAGMA foreign_key_check").fetchall() == []
        assert "idx_contacts_account" in [r[1] for r in db.execute("PRAGMA index_list(contacts)")]
        # Delete one account without removing the other's contact.
        db.execute("DELETE FROM contacts WHERE account_id = 1")
        assert db.execute("SELECT COUNT(*) FROM contacts WHERE account_id = 2").fetchone()[0] == 2
        db.close()
    print(f"PASS v23 -> v24 migration and account isolation, foreign_keys={int(fk)}")

for stage in ("after_create", "after_copy", "after_drop"):
    with tempfile.TemporaryDirectory() as d:
        db = sqlite3.connect(Path(d) / "test.db")
        setup(db)
        try:
            migrate(db, fail_step=stage)
            raise AssertionError("failure injection did not run")
        except RuntimeError as e:
            assert str(e) == "simulated interruption"
        assert db.execute("SELECT COUNT(*) FROM contacts").fetchone()[0] == 2
        assert "contacts_v24_migrating" not in [x[0] for x in db.execute("SELECT name FROM sqlite_master WHERE type='table'")]
        migrate(db)  # retry after simulated crash
        assert db.execute("SELECT COUNT(*) FROM contacts").fetchone()[0] == 2
        db.close()
    print(f"PASS atomic migration rollback/retry at {stage}")

with sqlite3.connect(":memory:") as db:
    db.execute("CREATE TABLE profile (id INTEGER PRIMARY KEY)")
    db.execute("INSERT INTO profile VALUES (1), (2)")
    db.execute(new_schema)
    db.execute("INSERT INTO contacts (id,account_id,first_name,phone) VALUES (88,1,'A',1)")
    db.execute("INSERT INTO contacts (id,account_id,first_name,phone) VALUES (88,2,'B',2)")
    assert db.execute("SELECT COUNT(*) FROM contacts WHERE id=88").fetchone()[0] == 2
print("PASS new-install schema allows shared contact IDs")
