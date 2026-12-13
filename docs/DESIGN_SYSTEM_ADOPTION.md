# Nebula Design Kit — dependency-safe adoption

Status: **Studio integrated; not a complete redesign of all messaging screens.**

## Source projects inspected (December 2026)

The following open-source Flutter UI projects are useful references. No external UI package is vendored in this changeset, and no upstream code was copied verbatim. The new components are original implementations using Flutter's Material widgets and existing `LibeNetPalette` colors.

| Project | Repository | Licence | Best use | Integration gate |
|---|---|---|---|---|
| Forui | https://github.com/duobaseio/forui | MIT for code; check bundled fonts separately | Minimal settings, dialogs, input controls | Forui 0.28+ needs Flutter 3.50+, higher than current pinned 3.44.3 |
| shadcn_flutter | https://github.com/sunarya-thito/shadcn_flutter | BSD-3-Clause | Desktop controls, tables, context menus | Current releases need Flutter >=3.47; introduce only after upgrading Flutter and testing interop |
| Flyer Chat | https://github.com/flyerhq/flutter_chat_ui | MIT (core package; verify full dependencies) | Conversation layout and message UI patterns | Existing Nebula chat models have edits, anti-delete, stickers and calls; preserve them and trial a separate adapter first |
| FlexColorScheme | https://github.com/rydmike/flex_color_scheme | BSD-3-Clause | Material color scheme helpers | Major versions can raise Flutter floor; no reason to replace custom palette immediately |
| flutter_animate | https://github.com/gskinner/flutter_animate | BSD-3-Clause | Subtle page and state transitions | Must respect Reduce Motion / disableAnimations; animations must not block chat interaction |
| macos_ui | https://github.com/macosui/macos_ui | MIT | Desktop-specific sidebar/navigation | Only in desktop shell, not a mobile-wide dependency |
| Lucide Icons | https://github.com/lucide-icons/lucide | ISC icon set; check wrapper license separately | Consistent iconography | Current app already uses Material Symbols; replacing all icons would add churn |

## Current integration

- `lib/frontend/design/nebula_design_tokens.dart`: semantic light/dark colors, spacing, radii, `ThemeExtension` interpolation.
- `lib/frontend/design/nebula_components.dart`: reusable interactive panel, feature tile, hero panel. No expensive backdrop blur.
- `lib/frontend/screens/profile/nebula_studio_screen.dart`: migrated to shared components.
- `lib/frontend/screens/profile/nebula_design_gallery_screen.dart`: live widget catalog, retains access to existing appearance settings.
- `lib/main.dart`: theme token attachment to both existing Material 3 themes.
- `test/nebula_design_tokens_test.dart`: unit and widget smoke tests (requires Flutter SDK).
- `scripts/check_nebula_design.py`: static source wiring check.

## Style contract

- Brand: deep-space backgrounds, vivid cyan accent, cold-white content, subtle blue-gray labels.
- Surfaces: one border + mild contrast; avoid stacked glass effects and gratuitous glowing outlines.
- Radius: 12 / 18 / 26 logical pixels. Spacing: 8 / 16 / 24.
- Keep color contrast suitable for regular text; don't use cyan on a similarly bright surface.
- Motion: respect `MediaQuery.disableAnimations`; prefer duration <300ms for navigation.
- Keep network operations, logs, tokens and WebViews out of visual components.
- Never add analytics, remote fonts or remote design assets merely to style the app.

## Next migration gates

1. Run `flutter pub get`, `flutter analyze`, `flutter test test/nebula_design_tokens_test.dart` and a full debug build on pinned 3.44.3.
2. Verify Studio on 360px phone, 600px tablet, 1280px desktop, dark/light/AMOLED themes, increased text scale and Reduce Motion.
3. Move reusable components into account, archive, privacy and settings pages incrementally. Preserve existing business logic.
4. After a tested Flutter SDK upgrade, benchmark Forui vs shadcn_flutter on a standalone settings page before choosing either as an external dependency.
5. If copying third-party widget source/assets, retain upstream license, copyright and NOTICE, document the exact revision and identify required attribution in `ATTRIBUTION.md`.

The application's existing GPL-3.0 obligations remain in force; a permissive UI library does not relicense the app.
