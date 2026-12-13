import 'package:flutter/material.dart';

import 'nebula_theme_config.dart';

/// Local WCAG 2.1 contrast audit. No analytics, network calls or remote SDK.
/// This checks explicit color pairs; translucent glass is device-dependent
/// and still needs an on-device visual accessibility review.
class NebulaThemeAccessibility {
  NebulaThemeAccessibility._();

  static const double minimumTextContrast = 4.5;

  static double contrast(Color foreground, Color background) {
    final a = foreground.computeLuminance() + .05;
    final b = background.computeLuminance() + .05;
    return a > b ? a / b : b / a;
  }

  static Map<String, double> audit(NebulaThemeProfile theme) => {
        'Основной текст / фон': contrast(theme.foreground, theme.canvas),
        'Основной текст / панель': contrast(theme.foreground, theme.panel),
        'Вторичный текст / панель': contrast(theme.muted, theme.panel),
        'Входящие сообщения': contrast(theme.incomingText, theme.incoming),
        'Исходящие сообщения': contrast(theme.outgoingText, theme.outgoing),
      };

  static Map<String, double> failures(NebulaThemeProfile theme) => {
        for (final pair in audit(theme).entries)
          if (pair.value < minimumTextContrast) pair.key: pair.value,
      };

  static Color readableOn(Color background) => _bestColor([background]);

  static Color _bestColor(Iterable<Color> backgrounds) {
    final colors = backgrounds.toList();
    if (colors.isEmpty) return Colors.white;
    double worst(Color foreground) => colors
        .map((b) => contrast(foreground, b))
        .reduce((a, b) => a < b ? a : b);
    return worst(Colors.black) > worst(Colors.white)
        ? Colors.black : Colors.white;
  }

  /// Adjust only textual colors. Keeps the owner's accents and glass effect.
  /// When two backgrounds demand opposite text colors, the result maximizes
  /// the worst pair; it does not falsely claim universal WCAG compliance.
  static NebulaThemeProfile repair(NebulaThemeProfile theme) {
    if (failures(theme).isEmpty) return theme;
    return theme.copyWith(
      preset: NebulaThemePreset.custom,
      foreground: _bestColor([theme.canvas, theme.panel]),
      muted: _bestColor([theme.panel]),
      incomingText: _bestColor([theme.incoming]),
      outgoingText: _bestColor([theme.outgoing]),
    );
  }
}
