#!/usr/bin/env python3
"""Heuristic delimiter/string balance only; not a Dart compiler."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
files=['lib/core/storage/app_database.dart', 'lib/core/storage/per_chat_json_store.dart', 'lib/core/storage/chat_encryption_store.dart', 'lib/core/storage/chat_wallpaper_store.dart', 'lib/core/storage/webapp_storage.dart', 'lib/backend/modules/cloud_storage.dart', 'lib/backend/modules/account.dart', 'test/nebula_account_purge_test.dart', 'lib/core/storage/contacts_schema.dart', 'test/nebula_contact_isolation_test.dart', 'lib/backend/modules/contacts.dart', 'lib/core/storage/account_data_scope.dart', 'lib/core/storage/token_storage.dart', 'lib/core/utils/media_cache.dart', 'lib/core/utils/download_history.dart', 'lib/core/crypto/encrypted_photo_cache.dart', 'lib/core/crypto/message_decryption_cache.dart', 'lib/core/crypto/encrypted_photo.dart', 'test/nebula_account_media_isolation_test.dart', 'test/nebula_memory_isolation_test.dart', 'lib/core/config/custom_font_service.dart']
files += [
  'lib/core/modules/nebula_modules.dart',
  'lib/core/search/nebula_local_search.dart',
  'lib/core/diagnostics/nebula_network_inspector.dart',
  'lib/core/background/nebula_background_health.dart',
  'lib/frontend/screens/profile/nebula_studio_screen.dart',
  'lib/frontend/screens/profile/nebula_studio_tools.dart',
  'lib/frontend/screens/profile/nebula_local_search_screen.dart',
  'test/nebula_network_inspector_test.dart',
  'test/nebula_background_health_test.dart',
  'test/nebula_modules_catalog_test.dart',
  'test/nebula_local_search_test.dart',
]
files += [
  'lib/core/config/nebula_theme_config.dart',
  'lib/frontend/design/nebula_design_tokens.dart',
  'lib/frontend/design/nebula_components.dart',
  'lib/frontend/screens/profile/nebula_theme_studio_screen.dart',
  'test/nebula_theme_studio_test.dart',
  'lib/core/storage/nebula_chat_theme_store.dart',
  'lib/frontend/design/nebula_scoped_chat_theme.dart',
  'lib/frontend/screens/chats/nebula_chat_theme_picker.dart',
  'lib/core/config/nebula_theme_accessibility.dart',
  'test/nebula_chat_theme_scope_test.dart',
  'test/nebula_theme_accessibility_test.dart',
]
opening='([{'; close=')]}'; mapping={')':'(',']':'[','}':'{'}
for rel in files:
 s=(root/rel).read_text(); stack=[]; i=0;n=len(s);line=1
 while i<n:
  c=s[i];
  if c=='\n': line+=1
  if s.startswith('//',i):
   j=s.find('\n',i+2); i=n if j<0 else j; continue
  if s.startswith('/*',i):
   j=s.find('*/',i+2)
   if j<0: raise AssertionError(f'{rel}:unterminated comment at {line}')
   line+=s[i:j+2].count('\n');i=j+2;continue
  # Recognize Dart single/triple and raw strings (no interpolation analysis).
  raw=(c in 'rR' and i+1<n and s[i+1] in "\"'")
  p=i+1 if raw else i
  if s[p:p+1] in ['"',"'"]:
   quote=s[p]; triple=s.startswith(quote*3,p); limit=3 if triple else 1
   j=p+limit
   while j<n:
    if not raw and s[j]=='\\': j+=2;continue
    if s.startswith(quote*limit,j): break
    j+=1
   if j>=n: raise AssertionError(f'{rel}:unterminated string at {line}')
   line+=s[i:j+limit].count('\n');i=j+limit;continue
  if c in opening:stack.append((c,line))
  elif c in close:
   if not stack or stack[-1][0]!=mapping[c]:raise AssertionError(f'{rel}:{line} unmatched {c} against {stack[-1] if stack else None}')
   stack.pop()
  i+=1
 if stack: raise AssertionError(f'{rel}:unclosed {stack[-1]}')
 print('PASS',rel)
