import 'package:flutter/material.dart';

import '../../core/config/nebula_theme_config.dart';
import '../../core/config/nebula_theme_accessibility.dart';
import 'nebula_design_tokens.dart';

/// Local appearance only. Overrides an individual chat's descendants without
/// changing the app theme, account state, or network identity.
class NebulaScopedChatTheme {
  NebulaScopedChatTheme._();

  static ThemeData apply(ThemeData base, NebulaThemeProfile profile) {
    final scheme = base.colorScheme.copyWith(
      brightness: profile.light ? Brightness.light : Brightness.dark,
      primary: profile.accent,
      onPrimary: NebulaThemeAccessibility.readableOn(profile.accent),
      primaryContainer: profile.outgoing,
      onPrimaryContainer: profile.outgoingText,
      surface: profile.canvas,
      onSurface: profile.foreground,
      onSurfaceVariant: profile.muted,
      surfaceContainerLowest: profile.canvas,
      surfaceContainerLow: profile.panel,
      surfaceContainer: profile.composer,
      surfaceContainerHigh: profile.raised,
      outline: profile.border,
      outlineVariant: profile.border,
    );
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: profile.canvas,
      canvasColor: profile.canvas,
      cardColor: profile.panel,
      dividerColor: profile.border,
      textTheme: base.textTheme.apply(
        bodyColor: profile.foreground,
        displayColor: profile.foreground,
      ),
      primaryTextTheme: base.primaryTextTheme.apply(
        bodyColor: profile.foreground,
        displayColor: profile.foreground,
      ),
      iconTheme: base.iconTheme.copyWith(color: profile.foreground),
      extensions: [
        for (final extension in base.extensions.values)
          if (extension is! NebulaDesignTokens) extension,
        NebulaDesignTokens.fromProfile(profile),
      ],
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: profile.panel,
        foregroundColor: profile.foreground,
      ),
    );
  }
}
