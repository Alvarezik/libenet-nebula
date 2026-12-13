#!/usr/bin/env python3
"""Local structural regression checks (not a Flutter compiler or network test)."""
from pathlib import Path
import re

root = Path(__file__).resolve().parent.parent
files = {
    'preferences': 'lib/core/privacy/nebula_privacy.dart',
    'pin': 'lib/core/privacy/nebula_app_lock.dart',
    'link': 'lib/core/privacy/external_link_policy.dart',
    'opener': 'lib/core/utils/link_opener.dart',
    'main': 'lib/main.dart',
    'overlay': 'lib/frontend/widgets/nebula_privacy_overlays.dart',
    'settings': 'lib/frontend/screens/profile/libenet_settings_screen.dart',
    'permissions': 'lib/frontend/screens/profile/nebula_permissions_screen.dart',
    'outbox': 'lib/frontend/screens/profile/nebula_outbox_screen.dart',
    'connection': 'lib/frontend/screens/profile/nebula_connection_screen.dart',
    'config': 'lib/core/config/libenet_settings.dart',
    'messages': 'lib/backend/modules/messages.dart',
    'comments': 'lib/backend/modules/comments.dart',
    'uploader': 'lib/backend/modules/file_uploader.dart',
}
texts = {key: (root / path).read_text() for key, path in files.items()}
checks = {
    'privacy defaults': ('preferences', 'ValueNotifier(true)'),
    'PIN in secure storage': ('pin', 'TokenStorage.writeSecure(_storageKey, verifier)'),
    'PIN KDF': ('pin', '_iterations = 120000'),
    'unlock screen barrier': ('overlay', 'NebulaAppLock.unlock(pin)'),
    'PIN loaded before UI': ('main', 'await NebulaAppLock.load();'),
    'lifecycle lock': ('main', 'NebulaAppLock.lock();'),
    'switcher mask': ('main', 'NebulaSwitcherMask()'),
    'external link validation': ('opener', 'ExternalLinkPolicy.inspect(uri)'),
    'external link consent': ('opener', 'showDialog<bool>('),
    'HTTP warning': ('link', 'ExternalLinkRisk.insecureHttp'),
    'phishing warning': ('link', 'ExternalLinkRisk.impersonation'),
    'outbox explicit retry': ('outbox', 'OutboxService.instance.flush()'),
    'connection uses existing state': ('connection', 'api.stateStream'),
    'permission audit no request': ('permissions', 'await permission.status'),
    'typing control in settings': ('settings', 'LibeNetSettings.setTypingIndicators'),
    'typing message guard': ('messages', 'if (!LibeNetSettings.typingIndicators.value) return;'),
    'typing comment guard': ('comments', 'if (!LibeNetSettings.typingIndicators.value) return;'),
    'typing file guard': ('uploader', 'if (LibeNetSettings.typingIndicators.value)'),
}
for name, (file, snippet) in checks.items():
    assert snippet in texts[file], f'{name}: missing {snippet}'

# Ensure new Dart files only import paths that actually exist.
for relative in files.values():
    path = root / relative
    for import_path in re.findall(r"^import\s+['\"]([^'\"]+)['\"]", path.read_text(), re.M):
        if import_path.startswith('.'):
            assert (path.parent / import_path).resolve().is_file(), (path, import_path)

assert '.request()' not in texts['permissions'], 'Permission review must not request access'
assert 'vpn_bypass' not in texts['connection']
assert 'RUST_LOG=debug' not in texts['connection']
print(f'PASS: {len(checks)} feature assertions and relative imports for {len(files)} files')
