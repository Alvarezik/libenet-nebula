#!/usr/bin/env python3
"""Static contract check for shared Nebula UI components (not a Dart compiler)."""
from pathlib import Path
p=Path(__file__).resolve().parents[1]
tokens=(p/'lib/frontend/design/nebula_design_tokens.dart').read_text()
comps=(p/'lib/frontend/design/nebula_components.dart').read_text()
studio=(p/'lib/frontend/screens/profile/nebula_studio_screen.dart').read_text()
gallery=(p/'lib/frontend/screens/profile/nebula_design_gallery_screen.dart').read_text()
main=(p/'lib/main.dart').read_text()
assert 'extends ThemeExtension<NebulaDesignTokens>' in tokens
assert 'NebulaDesignTokens light(' in tokens and 'NebulaDesignTokens dark(' in tokens
assert 'NebulaDesignTokens lerp(' in tokens
assert 'class NebulaPanel' in comps and 'class NebulaFeatureCard' in comps
assert 'class NebulaHeroPanel' in comps
assert 'NebulaHeroPanel(' in studio and 'NebulaFeatureCard(' in studio
assert 'screen = const NebulaDesignGalleryScreen();' in studio
assert 'const LibeNetSettingsScreen()' in gallery
assert 'NebulaDesignTokens.light(accent: light.primary)' in main
assert 'NebulaDesignTokens.dark(accent: dark.primary)' in main
assert 'testWidgets(' in (p/'test/nebula_design_tokens_test.dart').read_text()
assert 'Forui 0.28+' in (p/'docs/DESIGN_SYSTEM_ADOPTION.md').read_text()
print('PASS: shared tokens, Studio UI, gallery, Flutter test and license guidance')
