#!/usr/bin/env python3
"""Static platform privacy contracts + SQLite behavior smoke test.

This does NOT compile Flutter, execute Android backups or test iCloud behavior.
"""
from pathlib import Path
import re
import shutil
import sqlite3
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]

manifest = ET.parse(ROOT / 'android/app/src/main/AndroidManifest.xml').getroot()
android = '{http://schemas.android.com/apk/res/android}'
app = manifest.find('application')
assert app is not None
assert app.get(android + 'allowBackup') == 'false', 'Android backups must be disabled'
assert app.get(android + 'fullBackupContent') == '@xml/libenet_backup_rules'
assert app.get(android + 'dataExtractionRules') == '@xml/libenet_data_extraction_rules'

required = {'root', 'file', 'database', 'sharedpref', 'external',
            'device_root', 'device_file', 'device_database', 'device_sharedpref'}
xml = ROOT / 'android/app/src/main/res/xml'
def verify(section):
    exclusions = {e.attrib['domain'] for e in section.findall('exclude')
                  if e.attrib.get('path') == '.'}
    assert required.issubset(exclusions), f'{section.tag}: missing {required - exclusions}'

modern = ET.parse(xml/'libenet_data_extraction_rules.xml').getroot()
assert modern.tag == 'data-extraction-rules'
for section in ('cloud-backup','device-transfer'):
    node = modern.find(section)
    assert node is not None, f'missing {section}'
    verify(node)
legacy = ET.parse(xml/'libenet_backup_rules.xml').getroot()
assert legacy.tag == 'full-backup-content'
verify(legacy)
print('PASS Android: cloud, legacy and device-transfer backup exclusions')

swift_path = ROOT/'ios/Runner/AppDelegate.swift'
swift = swift_path.read_text()
for fragment in ('UIApplication.willResignActiveNotification',
                 'UIApplication.didBecomeActiveNotification',
                 'showPrivacyCover', 'hidePrivacyCover',
                 'setSwitcherShield', 'excludeDatabaseFromBackup',
                 'isExcludedFromBackup = true',
                 'fileURL.path.hasPrefix(home.path + "/")'):
    assert fragment in swift, f'Missing iOS privacy protection: {fragment}'
app_db = (ROOT/'lib/core/storage/app_database.dart').read_text()
for fragment in ('PRAGMA secure_delete = ON',
                 'PRAGMA temp_store = MEMORY',
                 'PRAGMA wal_checkpoint(TRUNCATE)',
                 "invokeMethod<bool>('excludeDatabaseFromBackup', target)"):
    assert (fragment in app_db or (fragment == "invokeMethod<bool>('excludeDatabaseFromBackup', target)" and "'excludeDatabaseFromBackup'" in app_db and 'cipherLocation?.path ?? target' in app_db)), f'Missing SQLite privacy contract: {fragment}'
privacy = (ROOT/'lib/core/privacy/nebula_privacy.dart').read_text()
assert 'await _syncNativeSwitcherShield();' in privacy
assert "'setSwitcherShield', switcherShield.value" in privacy
assert 'getApplicationSupportDirectory()).path' in app_db, 'New iOS database must use Application Support'
assert 'legacyExists = await File(legacyPath).exists()' in app_db
assert 'NebulaCipherDatabase.encryptedPath(legacyPath)' in app_db, 'Encrypted iOS legacy database must remain locatable'
import plistlib
with (ROOT/'ios/Runner/Info.plist').open('rb') as handle:
    plist = plistlib.load(handle)
assert plist.get('UIFileSharingEnabled') is False, 'iOS Documents file sharing must be disabled'
assert plist.get('LSSupportsOpeningDocumentsInPlace') is False, 'iOS Documents exposure must be disabled'
print('PASS iOS: native shield, private new-DB path, and file sharing restrictions')

# Validate SQLite semantics independently; this does not execute the Flutter DB.
with tempfile.TemporaryDirectory() as temp:
    db_path = Path(temp)/'test.db'
    db = sqlite3.connect(db_path)
    db.execute('PRAGMA secure_delete = ON')
    db.execute('PRAGMA temp_store = MEMORY')
    assert db.execute('PRAGMA secure_delete').fetchone()[0] == 1
    assert db.execute('PRAGMA temp_store').fetchone()[0] == 2
    db.execute('CREATE TABLE chat (payload TEXT NOT NULL)')
    marker = 'LIBENET_PRIVATE_DELETE_SENTINEL_' * 60
    db.execute('INSERT INTO chat VALUES (?)', (marker,))
    db.commit()
    assert marker.encode() in db_path.read_bytes(), 'Smoke-test sentinel not present'
    db.execute('DELETE FROM chat')
    db.commit()
    db.close()
    assert marker.encode() not in db_path.read_bytes(), 'SQLite deletion left plaintext sentinel'
print('PASS SQLite: secure_delete smoke test in temporary database')

if shutil.which('swiftc'):
    subprocess.run(['swiftc', '-frontend', '-parse', str(swift_path)], check=True)
    print('PASS Swift: native AppDelegate syntax parsed (not typechecked)')
else:
    print('SKIP Swift parser: unavailable on this runner')
