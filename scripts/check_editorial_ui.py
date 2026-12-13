#!/usr/bin/env python3
"""Code-level safeguards for the calmer default. Not a screenshot/render test."""
from pathlib import Path
root = Path(__file__).resolve().parents[1]
def read(path):
    return (root / path).read_text(encoding='utf-8')
profile = read('lib/core/config/nebula_theme_config.dart')
components = read('lib/frontend/design/nebula_components.dart')
studio = read('lib/frontend/screens/profile/nebula_studio_screen.dart')
gallery = read('lib/frontend/screens/profile/nebula_design_gallery_screen.dart')
style = read('lib/core/config/app_visual_style.dart')
settings = read('lib/frontend/widgets/settings_card.dart')
assert 'this.glowStrength = 0' in profile
assert 'this.gradient = false' in profile
assert 'cardRadius: 14, bubbleRadius: 15, navRadius: 18' in profile
assert 'VisualStyle.materialYou' in style
assert 'liquidGlass' in style  # Liquid Glass still opt-in.
assert 'class NebulaHeroPanel' in components
assert 'BoxShadow(' not in components
assert 'LinearGradient(' not in components
assert 'NebulaFeatureCard(' in studio and 'NebulaHeroPanel(' in studio
assert 'СООБЩЕНИЯ' in studio and 'СЕТЬ И ФОН' in studio
assert 'SliverGrid' not in studio
assert 'BackdropFilter(' in components  # Optional glass remains supported.
assert '_ExampleBubble' in gallery and 'NebulaThemeStudioScreen' in gallery
assert 'VisualStyle.materialYou' in settings
print('PASS: neutral default, no mandatory effects, grouped tools, real component specimens, optional glass')
