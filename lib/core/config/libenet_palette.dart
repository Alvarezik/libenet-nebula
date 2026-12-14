import 'package:flutter/material.dart';

/// LibeNet Nebula design tokens taken from the supplied space/cyan brand artwork.
abstract final class LibeNetPalette {
  static const ink = Color(0xFF101A20);
  static const voidBlack = Color(0xFF0C1216);
  static const midnight = Color(0xFF12191E);
  static const surface = Color(0xFF171F24);
  static const surfaceRaised = Color(0xFF202A30);
  static const cyan = Color(0xFF2ED8C3);
  static const cyanGlow = Color(0xFF7CE8DB);
  static const ice = Color(0xFFECF2F4);
  static const silver = Color(0xFFB2BFC6);
  static const divider = Color(0xFF2B373E);

  static ColorScheme darkScheme(ColorScheme base, {bool amoled = false, Color? accent}) {
    return base.copyWith(
      primary: accent ?? base.primary, onPrimary: ink,
      primaryContainer: const Color(0xFF124644),
      onPrimaryContainer: ice,
      secondary: silver, onSecondary: ink,
      secondaryContainer: const Color(0xFF27373D),
      onSecondaryContainer: ice,
      tertiary: cyanGlow, onTertiary: ink,
      surface: amoled ? Colors.black : voidBlack,
      onSurface: ice,
      onSurfaceVariant: silver,
      surfaceContainerLowest: amoled ? Colors.black : ink,
      surfaceContainerLow: amoled ? const Color(0xFF040A0D) : midnight,
      surfaceContainer: amoled ? const Color(0xFF071216) : surface,
      surfaceContainerHigh: amoled ? const Color(0xFF0D1B20) : surfaceRaised,
      surfaceContainerHighest: const Color(0xFF33454A),
      outline: divider,
      outlineVariant: const Color(0xFF26333A),
      inverseSurface: ice,
      onInverseSurface: ink,
      inversePrimary: const Color(0xFF006F69),
    );
  }

  static ColorScheme lightScheme(ColorScheme base, {Color? accent}) => base.copyWith(
    primary: accent == cyan ? const Color(0xFF006E6A) : base.primary,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFB4F8F0),
    onPrimaryContainer: ink,
    secondary: const Color(0xFF45616D),
    tertiary: const Color(0xFF007F79),
    surface: const Color(0xFFF2FBFD),
    onSurface: ink,
    surfaceContainerLow: const Color(0xFFE6F4F7),
    surfaceContainer: const Color(0xFFDDF0F2),
    surfaceContainerHigh: const Color(0xFFCAE6E8),
    surfaceContainerHighest: const Color(0xFFB9DCE0),
    outline: const Color(0xFF87A9B1),
    outlineVariant: const Color(0xFFB5D2D7),
  );

  static Color readableOn(Color color, Color background, {double minRatio = 4.5}) {
    if (_contrastRatio(color, background) >= minRatio) return color;
    final hsl = HSLColor.fromColor(color);
    final lighten = background.computeLuminance() < 0.5;
    for (var i = 1; i <= 20; i++) {
      final delta = (i / 20) * (lighten ? (1.0 - hsl.lightness) : hsl.lightness);
      final nextL = lighten
          ? (hsl.lightness + delta).clamp(0.0, 1.0)
          : (hsl.lightness - delta).clamp(0.0, 1.0);
      final candidate = hsl.withLightness(nextL).toColor();
      if (_contrastRatio(candidate, background) >= minRatio) return candidate;
    }
    return lighten ? ice : ink;
  }

  static double _contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final bright = la > lb ? la : lb;
    final dark = la > lb ? lb : la;
    return (bright + 0.05) / (dark + 0.05);
  }
}
