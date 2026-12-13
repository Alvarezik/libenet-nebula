#!/usr/bin/env python3
"""Static guardrails for the Nebula private-draft and contact-cache migration.

Does not prove runtime cryptographic security. Run Flutter tests separately.
"""
from pathlib import Path
base = Path(__file__).resolve().parents[1]
store = (base/'lib/core/storage/per_chat_json_store.dart').read_text()
drafts = (base/'lib/core/storage/draft_store.dart').read_text()
messages = (base/'lib/backend/modules/messages.dart').read_text()
ui = (base/'lib/frontend/screens/profile/libenet_settings_screen.dart').read_text()
contact = messages.split('class ContactCache {', 1)[1].split('class TranscriptionResult {', 1)[0]
checks = {
    'drafts request secure backing': 'secure: true' in drafts,
    'store uses secure keychain backend': 'TokenStorage.writeSecure(_secureKey' in store,
    'store reads secure keychain backend': 'TokenStorage.readSecure(_secureKey)' in store,
    'legacy prefs removed': 'prefs.remove(_prefsKey)' in store,
    'secure writes do not fall back to plaintext': 'if (_secure)' in store and 'Keep the draft in memory' in store,
    'secure backing status visible': 'securePersistenceAvailable' in ui,
    'contact cache not serialized': 'prefs.setString' not in contact and 'writeSecure' not in contact,
    'legacy contact cache wiped': 'prefs.remove(_legacyPrefsKey)' in contact,
    'contact cache cleared on account change': 'static void clear()' in contact,
    'test for legacy cache wipe': (base/'test/nebula_sensitive_cache_test.dart').exists(),
}
for name, passed in checks.items():
    print(('PASS' if passed else 'FAIL') + ': ' + name)
if not all(checks.values()):
    raise SystemExit(1)
print('All static sensitive-storage guards passed. Runtime verification still required.')
