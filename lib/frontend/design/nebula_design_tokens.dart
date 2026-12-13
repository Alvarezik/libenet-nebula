import 'package:flutter/material.dart';

import '../../core/config/libenet_palette.dart';
import '../../core/config/nebula_theme_config.dart';

/// Theme extension shared by Nebula-specific widgets and Material 3.
/// Individual colors and geometry come from a persisted local theme profile.
@immutable
class NebulaDesignTokens extends ThemeExtension<NebulaDesignTokens> {
  const NebulaDesignTokens({
    required this.background,
    required this.panel,
    required this.panelElevated,
    required this.border,
    required this.foreground,
    required this.muted,
    required this.accent,
    required this.accentGlow,
    this.incoming = const Color(0xFF15333D),
    this.outgoing = const Color(0xFF064F52),
    this.incomingText = LibeNetPalette.ice,
    this.outgoingText = LibeNetPalette.ice,
    this.navigation = LibeNetPalette.surfaceRaised,
    this.composer = LibeNetPalette.surface,
    this.cardRadius = 14,
    this.bubbleRadius = 15,
    this.navRadius = 18,
    this.spacingScale = 1,
    this.surfaceOpacity = 1,
    this.bubbleOpacity = 1,
    this.glassBlur = 15,
    this.glowStrength = 0,
    this.motionSpeed = 1,
    this.glass = false,
    this.gradient = false,
    this.reduceEffects = false,
  });

  final Color background, panel, panelElevated, border, foreground, muted;
  final Color accent, accentGlow, incoming, outgoing, incomingText, outgoingText;
  final Color navigation, composer;
  final double cardRadius, bubbleRadius, navRadius, spacingScale;
  final double surfaceOpacity, bubbleOpacity, glassBlur, glowStrength, motionSpeed;
  final bool glass, gradient, reduceEffects;

  static const double radiusSmall = 12;
  static const double radiusMedium = 18;
  static const double radiusLarge = 20;
  static const double spacingSmall = 8;
  static const double spacingMedium = 16;
  static const double spacingLarge = 24;

  static NebulaDesignTokens fromProfile(NebulaThemeProfile s) =>
      NebulaDesignTokens(
        background: s.canvas, panel: s.panel, panelElevated: s.raised,
        border: s.border, foreground: s.foreground, muted: s.muted,
        accent: s.accent, accentGlow: s.glow,
        incoming: s.incoming, outgoing: s.outgoing,
        incomingText: s.incomingText, outgoingText: s.outgoingText,
        navigation: s.navigation, composer: s.composer,
        cardRadius: s.cardRadius, bubbleRadius: s.bubbleRadius,
        navRadius: s.navRadius, spacingScale: s.spacing,
        surfaceOpacity: s.surfaceOpacity, bubbleOpacity: s.bubbleOpacity,
        glassBlur: s.blur, glowStrength: s.glowStrength,
        motionSpeed: s.motionSpeed, glass: s.glass,
        gradient: s.gradient, reduceEffects: s.reduceEffects,
      );

  static NebulaDesignTokens dark({Color accent = LibeNetPalette.cyan}) =>
      NebulaDesignTokens(
        background: LibeNetPalette.voidBlack,
        panel: LibeNetPalette.surface,
        panelElevated: LibeNetPalette.surfaceRaised,
        border: LibeNetPalette.divider,
        foreground: LibeNetPalette.ice,
        muted: LibeNetPalette.silver,
        accent: accent,
        accentGlow: LibeNetPalette.cyanGlow,
      );

  static NebulaDesignTokens light({Color accent = const Color(0xFF006E6A)}) =>
      NebulaDesignTokens(
        background: const Color(0xFFF2FBFD),
        panel: const Color(0xFFFFFFFF),
        panelElevated: const Color(0xFFE6F4F7),
        border: const Color(0xFFB5D2D7),
        foreground: LibeNetPalette.ink,
        muted: const Color(0xFF49636D),
        accent: accent,
        accentGlow: const Color(0xFF008D86),
        incoming: const Color(0xFFFFFFFF),
        outgoing: const Color(0xFFB4F8F0),
        incomingText: const Color(0xFF031218),
        outgoingText: const Color(0xFF031218),
        navigation: const Color(0xFFE6F4F7),
        composer: const Color(0xFFFFFFFF),
      );

  static NebulaDesignTokens of(BuildContext context) =>
      Theme.of(context).extension<NebulaDesignTokens>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark() : light());

  @override
  NebulaDesignTokens copyWith({
    Color? background, Color? panel, Color? panelElevated,
    Color? border, Color? foreground, Color? muted, Color? accent,
    Color? accentGlow,
  }) => NebulaDesignTokens(
    background: background ?? this.background,
    panel: panel ?? this.panel,
    panelElevated: panelElevated ?? this.panelElevated,
    border: border ?? this.border,
    foreground: foreground ?? this.foreground,
    muted: muted ?? this.muted,
    accent: accent ?? this.accent,
    accentGlow: accentGlow ?? this.accentGlow,
    incoming: incoming, outgoing: outgoing,
    incomingText: incomingText, outgoingText: outgoingText,
    navigation: navigation, composer: composer,
    cardRadius: cardRadius, bubbleRadius: bubbleRadius,
    navRadius: navRadius, spacingScale: spacingScale,
    surfaceOpacity: surfaceOpacity, bubbleOpacity: bubbleOpacity,
    glassBlur: glassBlur, glowStrength: glowStrength, motionSpeed: motionSpeed,
    glass: glass, gradient: gradient, reduceEffects: reduceEffects,
  );

  @override
  NebulaDesignTokens lerp(
    covariant ThemeExtension<NebulaDesignTokens>? other, double t,
  ) {
    if (other is! NebulaDesignTokens) return this;
    double ld(double a, double b) => a + (b - a) * t;
    return NebulaDesignTokens(
      background: Color.lerp(background, other.background, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      panelElevated: Color.lerp(panelElevated, other.panelElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t)!,
      incoming: Color.lerp(incoming, other.incoming, t)!,
      outgoing: Color.lerp(outgoing, other.outgoing, t)!,
      incomingText: Color.lerp(incomingText, other.incomingText, t)!,
      outgoingText: Color.lerp(outgoingText, other.outgoingText, t)!,
      navigation: Color.lerp(navigation, other.navigation, t)!,
      composer: Color.lerp(composer, other.composer, t)!,
      cardRadius: ld(cardRadius, other.cardRadius),
      bubbleRadius: ld(bubbleRadius, other.bubbleRadius),
      navRadius: ld(navRadius, other.navRadius),
      spacingScale: ld(spacingScale, other.spacingScale),
      surfaceOpacity: ld(surfaceOpacity, other.surfaceOpacity),
      bubbleOpacity: ld(bubbleOpacity, other.bubbleOpacity),
      glassBlur: ld(glassBlur, other.glassBlur),
      glowStrength: ld(glowStrength, other.glowStrength),
      motionSpeed: ld(motionSpeed, other.motionSpeed),
      glass: t < .5 ? glass : other.glass,
      gradient: t < .5 ? gradient : other.gradient,
      reduceEffects: t < .5 ? reduceEffects : other.reduceEffects,
    );
  }
}
