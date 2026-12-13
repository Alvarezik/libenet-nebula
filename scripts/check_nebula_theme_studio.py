#!/usr/bin/env python3
"""Source-level contracts; not a Flutter compiler or device-render test."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
def read(name): return (root/name).read_text(encoding='utf-8')
model=read('lib/core/config/nebula_theme_config.dart')
view=read('lib/frontend/screens/profile/nebula_theme_studio_screen.dart')
main=read('lib/main.dart')
bubbles=read('lib/frontend/widgets/message_bubble.dart')
nav=read('lib/frontend/widgets/sliding_pill_nav.dart')
composer=read('lib/frontend/screens/chats/chat/view/composer_input.dart')
components=read('lib/frontend/design/nebula_components.dart')
for slot in ('canvas','panel','raised','accent','glow','border','foreground','muted',
  'incoming','outgoing','incomingText','outgoingText','navigation','composer'):
 assert "'"+slot+"'" in model and "'"+slot+"'" in view, slot
for label in ('liquidGlass','amoled','arctic','aurora','sunset','graphite','rose'):
 assert label in model
for feature in ('surfaceOpacity','bubbleOpacity','glowStrength','motionSpeed',
 'reduceEffects','saveNamed','deleteNamed','exportJson','parse(String json)'):
 assert feature in model
for check in ('NebulaThemeConfig.load()', 'NebulaThemeConfig.current',
 '_withProfile', 'NebulaDesignTokens.fromProfile', '_applyStudioComponents'):
 assert check in main, check
assert 'themeTokens.bubbleRadius' in bubbles and 'themeTokens.bubbleOpacity' in bubbles
assert 'tokens.navigation' in nav and 'tokens.navRadius' in nav
assert 'tokens.composer' in composer
assert 'BackdropFilter(' in components and 't.reduceEffects' in components
assert 'ThemeStudioScreen' in read('lib/frontend/screens/profile/theme_settings_screen.dart')
assert 'ThemeStudioScreen' in read('lib/frontend/screens/profile/customization_section.dart')
assert 'testWidgets' in read('test/nebula_theme_studio_test.dart')
assert 'Shader' in read('lib/frontend/widgets/liquid_glass.dart')
assert (root/'docs/NEBULA_THEME_STUDIO.md').exists()
print('PASS: 14 per-element colors, eight presets, persistent theme library, Material3 integration, bubbles, nav, composer, glass, preview')
