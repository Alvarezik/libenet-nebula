# Nebula Chat Skins & Contrast Guard — v0.2.2

## What changed

* Open a conversation → ⋮ → **Тема этого чата**.
* Pick any of the eight original Theme Studio presets, a locally named custom
  profile, or **Как во всём приложении** to restore inherited colors.
* A choice takes effect in the chat subtree only. It does not change the main
  theme, transmit data to MAX, alter the account identity or change a peer's UI.
* Theme settings are serialized in the account/chat scoped secure store. When
  secure storage is unavailable the state remains in memory only, with a notice.
  Removing the account also removes the saved chat skins.
* Theme Studio → **Цвета** now audits five text/background color pairs and
  offers **Улучшить читаемость** to automatically select black/white text to
  maximize minimum contrast while retaining user-selected accents and materials.
  No correction happens without tapping the button.

## Source research

* Telegram implements per-chat themes: https://telegram.org/blog/chat-themes-interactive-emoji-read-receipts
* Flutter recommends nested ThemeData for widget subtrees: https://docs.flutter.dev/cookbook/design/themes
* Flutter encourages text contrast >= 4.5:1: https://docs.flutter.dev/ui/accessibility
* Flutter's ThemeExtension pattern: https://api.flutter.dev/flutter/material/ThemeExtension-class.html

No third-party UI code was copied; the implementation uses Material/ThemeExtension
already present in Nebula.

## Validation / limitations

```
python3 scripts/check_chat_theme_scoping.py
python3 scripts/check_dart_source_shape.py
flutter test test/nebula_chat_theme_scope_test.dart
flutter test test/nebula_theme_accessibility_test.dart
flutter analyze
```

Static checks cannot establish Flutter compilation or secure-storage behavior
on Android/iOS. Theme glass/transparency requires visual accessibility testing;
contrast measurement is on nominal opaque color pairs, not arbitrary backdrops.
A chat skin is a local presentation feature, not Telegram theme-syncing.
