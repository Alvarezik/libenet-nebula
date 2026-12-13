# Nebula Theme Studio

New editor: Settings → Customization → **Nebula Theme Studio**, or Settings → Theme → Theme Studio, or Studio → Nebula UI.

## Available presets

Nebula Original, Liquid Glass, AMOLED Void, Arctic Light, Aurora, Solar Flare, Graphite, Rose Quartz. Any preset can be changed into a custom theme.

## User-editable controls

- **14 color slots**: application backdrop, cards, elevated panels, accent, glow, borders, text, secondary text, incoming bubbles, outgoing bubbles, their respective text colors, navigation bar and message composer.
- **Geometry**: independent card, bubble, and navigation radii, spacing density.
- **Materials**: panel alpha, bubble alpha, backdrop blur, glow strength, gradients, shader/frosted glass, reduced-effects mode.
- **Motion**: motion-speed multiplier, system reduced-motion respected by preview and panels.
- **Library**: save, select, delete up to 24 themes; JSON clipboard export/import; 12 KB document limit and validation. No remote styles, images, analytics, account data, JavaScript, or plugins.
- **Existing screens**: font scaling, wallpaper and the original theme schedule remain accessible through Settings.

## Implementation

Theme profiles are stored locally with SharedPreferences under `libenet_nebula_theme_v1`. This data is appearance-only and contains no secrets. `NebulaThemeConfig.current` updates the application's Material 3 `ColorScheme`, `NebulaDesignTokens`, Material cards/app bars/fields, chat bubbles, navigation pill, composer and Nebula panels. Existing Appearance/Accent values remain active until a user chooses a Studio theme. The editor updates the preview immediately and coalesces disk writes. Presets select the matching light/dark display mode.

The **Liquid Glass** option attempts the already bundled fragment shader on GPUs that support it. Otherwise the native Flutter `BackdropFilter` provides a frost effect. Expensive effects can be disabled manually, and the system's reduce-motion preference is honored. Glass is off in the default preset; no third-party shader package is required.

## Compatibility and limitations

This is a broad first-pass design-token integration, **not** a claim that every legacy hard-coded animation, custom text renderer, or brand illustration has been converted. Additional screens still contain bespoke style constants. Animated and shader behaviors need real GPU/device performance tests.

Run:

```bash
flutter pub get
flutter analyze
flutter test test/nebula_theme_studio_test.dart
flutter test test/nebula_design_tokens_test.dart
```
