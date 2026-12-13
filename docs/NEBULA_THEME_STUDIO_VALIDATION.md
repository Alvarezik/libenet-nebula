# Theme Studio — validation checkpoint (2026-12-12)

## Delivered code

- `lib/core/config/nebula_theme_config.dart`: versioned, local-only theme profiles, eight presets, 14 color slots, geometry and effects; migration-friendly opt-in, serialized saves, bounded validated JSON, named-theme library.
- `lib/frontend/screens/profile/nebula_theme_studio_screen.dart`: functional theme editor, preset picker, color editor (HSV/HEX), sliders, toggles, real-time local preview, contrast warning, import/export, theme library.
- `lib/frontend/design/nebula_design_tokens.dart` and `nebula_components.dart`: ThemeExtension plus bounded/fallback glass surfaces.
- Material 3 theme wiring in `lib/main.dart`, real bubble styling in `message_bubble.dart`, nav in `sliding_pill_nav.dart` and composer in `chat/view/composer_input.dart`.
- Settings/Appearance and Studio entrypoints; Flutter unit and widget tests; source contract check in CI.

## Completed in this editing environment

- All 17 non-network Python regression scripts: PASS.
- Heuristic Dart delimiter check, including all newly introduced Dart files: PASS.
- YAML (`pubspec.yaml`), Cargo TOML and Android XML parsing: PASS.
- Android native build-script Bash syntax: PASS.
- Output ZIP full CRC test: PASS after archive creation.
- Flutter API compatibility cross-check: `AppBarThemeData` and `InputDecorationThemeData` are required by Flutter >=3.35, included here.

## Not claimed

- `flutter analyze` / `flutter test`: NOT RUN (Flutter/Dart SDK absent).
- Rust compile and app launch: NOT RUN.
- Android / iOS / desktop theme rendering, smooth animations, frame timing, shader behavior and accessibility device tests: NOT RUN.
- Existing custom-rendered legacy screens may still contain hard-coded colors/shapes; app-wide Material/ThemeExtension plus key chat components are integrated, but pixel-perfect per-element coverage is not yet verified.

## Reproduce in CI / locally

```sh
flutter pub get
flutter gen-l10n
flutter analyze
flutter test test/nebula_theme_studio_test.dart
flutter test test/nebula_design_tokens_test.dart
flutter test
flutter build apk --debug --flavor nebula
```

Manual QA: switch all eight presets, import/export with Unicode names, restart app and check persistence, ensure old Accent settings persist before first Studio opt-in, test large font scales, open chats with text/voice/media, toggle shader glass on an Impeller-capable device and a fallback renderer, activate OS Reduce Motion, navigate while rotating/resizing, check battery/frames and memory under long chats.
