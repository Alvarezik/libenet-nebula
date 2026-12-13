#!/usr/bin/env python3
"""Source-level invariants for local chat skins; NOT a Flutter compile."""
from pathlib import Path
r = Path(__file__).resolve().parents[1]
read=lambda p:(r/p).read_text(encoding='utf-8')
store=read('lib/core/storage/nebula_chat_theme_store.dart')
chat=read('lib/frontend/screens/chats/chat_screen.dart')
scoped=read('lib/frontend/design/nebula_scoped_chat_theme.dart')
picker=read('lib/frontend/screens/chats/nebula_chat_theme_picker.dart')
account=read('lib/backend/modules/account.dart')
contrast=read('lib/core/config/nebula_theme_accessibility.dart')
editor=read('lib/frontend/screens/profile/nebula_theme_studio_screen.dart')
assert 'PerChatJsonStore<NebulaThemeProfile>' in store
assert 'secure: true' in store and 'write(accountId, chatId, profile)' in store
assert 'NebulaThemeProfile.parse(raw)' in store
assert 'NebulaChatThemeStore.instance.clearAccount(accountId)' in account
assert '_loadChatTheme()' in chat and 'removeListener(_applyChatTheme)' in chat
assert 'NebulaScopedChatTheme.apply(Theme.of(context), chatProfile)' in chat
assert "label: 'Тема этого чата'" in chat
assert 'ChatMenuItem' in chat and '_openChatThemePicker' in chat
assert 'ThemeData apply(ThemeData base, NebulaThemeProfile profile)' in scoped
assert 'NebulaDesignTokens.fromProfile(profile)' in scoped
assert 'extensions: [' in scoped and 'base.extensions.values' in scoped
assert 'widget.accountId, widget.chatId' in picker
assert 'NebulaThemeConfig.savedThemes()' in picker
assert 'store.securePersistenceAvailable.value' in picker
assert 'double contrast(Color foreground, Color background)' in contrast
assert 'minimumTextContrast = 4.5' in contrast
assert "onRepair: ()" in editor and 'NebulaThemeAccessibility.repair' in editor
assert 'testWidgets' in read('test/nebula_chat_theme_scope_test.dart')
assert 'NebulaThemeAccessibility.failures' in read('test/nebula_theme_accessibility_test.dart')
print('PASS: secure scoped themes, per-account purge, chooser, subtree themes, WCAG checker')
