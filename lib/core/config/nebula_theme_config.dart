import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A local-only, versioned, portable theme document. No image URLs or remote
/// fonts: importing a theme cannot cause network requests or run code.
enum NebulaThemePreset {
  nebula,
  liquidGlass,
  amoled,
  arctic,
  aurora,
  sunset,
  graphite,
  rose,
  custom,
}

extension NebulaThemePresetLabel on NebulaThemePreset {
  String get label => switch (this) {
    NebulaThemePreset.nebula => 'Nebula Original',
    NebulaThemePreset.liquidGlass => 'Liquid Glass',
    NebulaThemePreset.amoled => 'AMOLED Void',
    NebulaThemePreset.arctic => 'Arctic Light',
    NebulaThemePreset.aurora => 'Aurora',
    NebulaThemePreset.sunset => 'Solar Flare',
    NebulaThemePreset.graphite => 'Graphite',
    NebulaThemePreset.rose => 'Rose Quartz',
    NebulaThemePreset.custom => 'Моя тема',
  };
}

@immutable
class NebulaThemeProfile {
  const NebulaThemeProfile({
    required this.preset,
    required this.light,
    required this.canvas,
    required this.panel,
    required this.raised,
    required this.accent,
    required this.glow,
    required this.border,
    required this.foreground,
    required this.muted,
    required this.incoming,
    required this.outgoing,
    required this.incomingText,
    required this.outgoingText,
    required this.navigation,
    required this.composer,
    this.cardRadius = 14,
    this.bubbleRadius = 15,
    this.navRadius = 18,
    this.spacing = 1,
    this.surfaceOpacity = 1,
    this.bubbleOpacity = 1,
    this.blur = 15,
    this.glowStrength = 0,
    this.motionSpeed = 1,
    this.glass = false,
    this.gradient = false,
    this.reduceEffects = false,
  });

  final NebulaThemePreset preset;
  final bool light;
  final Color canvas, panel, raised, accent, glow, border, foreground, muted;
  final Color incoming, outgoing, incomingText, outgoingText, navigation, composer;
  final double cardRadius, bubbleRadius, navRadius, spacing;
  final double surfaceOpacity, bubbleOpacity, blur, glowStrength, motionSpeed;
  final bool glass, gradient, reduceEffects;

  static NebulaThemeProfile fromPreset(NebulaThemePreset preset) {
    switch (preset) {
      case NebulaThemePreset.amoled:
        return fromPreset(NebulaThemePreset.nebula).copyWith(
          preset: preset, canvas: Colors.black, panel: const Color(0xFF080C0E),
          raised: const Color(0xFF10181B), glowStrength: .12,
          gradient: false, reduceEffects: true);
      case NebulaThemePreset.liquidGlass:
        return fromPreset(NebulaThemePreset.nebula).copyWith(
          preset: preset, glass: true, blur: 23, surfaceOpacity: .46,
          glowStrength: .48, cardRadius: 28, navRadius: 36);
      case NebulaThemePreset.arctic:
        return fromPreset(NebulaThemePreset.nebula).copyWith(
          preset: preset, light: true, canvas: const Color(0xFFF1F9FA),
          panel: const Color(0xFFFFFFFF), raised: const Color(0xFFE0F0F3),
          accent: const Color(0xFF087F80), glow: const Color(0xFF14B5B5),
          border: const Color(0xFFBED5DA), foreground: const Color(0xFF102B34),
          muted: const Color(0xFF4C6570), incoming: const Color(0xFFFFFFFF),
          outgoing: const Color(0xFFC8F2EF), incomingText: const Color(0xFF102B34),
          outgoingText: const Color(0xFF083F3F), navigation: const Color(0xFFE5F3F5),
          composer: const Color(0xFFFFFFFF), glowStrength: .12);
      case NebulaThemePreset.aurora:
        return fromPreset(NebulaThemePreset.nebula).copyWith(
          preset: preset, canvas: const Color(0xFF080B22),
          panel: const Color(0xFF171E3E), raised: const Color(0xFF242A52),
          accent: const Color(0xFF9E84FC), glow: const Color(0xFF6DFEE3),
          border: const Color(0xFF474576), outgoing: const Color(0xFF493D82),
          incoming: const Color(0xFF252C54), navigation: const Color(0xFF171E3E),
          composer: const Color(0xFF212848));
      case NebulaThemePreset.sunset:
        return fromPreset(NebulaThemePreset.nebula).copyWith(
          preset: preset, canvas: const Color(0xFF1F1019), panel: const Color(0xFF31202B),
          raised: const Color(0xFF432A34), accent: const Color(0xFFFFAA6B),
          glow: const Color(0xFFFFBCAA), border: const Color(0xFF6B444A),
          outgoing: const Color(0xFF633E49), incoming: const Color(0xFF3E2B37),
          navigation: const Color(0xFF35212C), composer: const Color(0xFF432A34));
      case NebulaThemePreset.graphite:
        return fromPreset(NebulaThemePreset.nebula).copyWith(
          preset: preset, canvas: const Color(0xFF111316), panel: const Color(0xFF1D2126),
          raised: const Color(0xFF2B3037), accent: const Color(0xFFB7C8DD),
          glow: const Color(0xFFE0EAF8), border: const Color(0xFF3A424B),
          incoming: const Color(0xFF2B3037), outgoing: const Color(0xFF3B4752),
          navigation: const Color(0xFF20272D), composer: const Color(0xFF252D34),
          gradient: false, glowStrength: 0, reduceEffects: true);
      case NebulaThemePreset.rose:
        return fromPreset(NebulaThemePreset.nebula).copyWith(
          preset: preset, canvas: const Color(0xFF190F22), panel: const Color(0xFF2E1C3D),
          raised: const Color(0xFF422B51), accent: const Color(0xFFFF8DC9),
          glow: const Color(0xFFFFB1DA), border: const Color(0xFF69446E),
          outgoing: const Color(0xFF683B70), incoming: const Color(0xFF3B2A4A),
          navigation: const Color(0xFF32203D), composer: const Color(0xFF422B51));
      case NebulaThemePreset.custom:
      case NebulaThemePreset.nebula:
        return const NebulaThemeProfile(
          preset: NebulaThemePreset.nebula, light: false,
          canvas: Color(0xFF0C1216), panel: Color(0xFF171F24),
          raised: Color(0xFF202A30), accent: Color(0xFF54C6B9),
          glow: Color(0xFF89D9D0), border: Color(0xFF303D44),
          foreground: Color(0xFFE7EDEF), muted: Color(0xFF9BA8AF),
          incoming: Color(0xFF232C32), outgoing: Color(0xFF264946),
          incomingText: Color(0xFFE7EDEF), outgoingText: Color(0xFFE7EDEF),
          navigation: Color(0xFF171F24), composer: Color(0xFF202A30),
          cardRadius: 14, bubbleRadius: 15, navRadius: 18,
          gradient: false, glowStrength: 0);
    }
  }

  /// All user-editable color slots, keyed by stable, portable identifiers.
  Map<String, Color> get colors => {
    'canvas': canvas, 'panel': panel, 'raised': raised, 'accent': accent,
    'glow': glow, 'border': border, 'foreground': foreground, 'muted': muted,
    'incoming': incoming, 'outgoing': outgoing,
    'incomingText': incomingText, 'outgoingText': outgoingText,
    'navigation': navigation, 'composer': composer,
  };

  Color colorFor(String slot) => colors[slot] ?? accent;

  NebulaThemeProfile withColor(String slot, Color value) {
    final map = Map<String, dynamic>.from(toJson());
    if (colors.containsKey(slot)) {
      map[slot] = value.toARGB32();
    }
    map['preset'] = NebulaThemePreset.custom.name;
    return NebulaThemeProfile.fromJson(map);
  }

  NebulaThemeProfile copyWith({
    NebulaThemePreset? preset, bool? light,
    Color? canvas, Color? panel, Color? raised, Color? accent, Color? glow,
    Color? border, Color? foreground, Color? muted,
    Color? incoming, Color? outgoing, Color? incomingText, Color? outgoingText,
    Color? navigation, Color? composer,
    double? cardRadius, double? bubbleRadius, double? navRadius,
    double? spacing, double? surfaceOpacity, double? bubbleOpacity,
    double? blur, double? glowStrength, double? motionSpeed,
    bool? glass, bool? gradient, bool? reduceEffects,
  }) => NebulaThemeProfile(
    preset: preset ?? this.preset, light: light ?? this.light,
    canvas: canvas ?? this.canvas, panel: panel ?? this.panel,
    raised: raised ?? this.raised, accent: accent ?? this.accent,
    glow: glow ?? this.glow, border: border ?? this.border,
    foreground: foreground ?? this.foreground, muted: muted ?? this.muted,
    incoming: incoming ?? this.incoming, outgoing: outgoing ?? this.outgoing,
    incomingText: incomingText ?? this.incomingText,
    outgoingText: outgoingText ?? this.outgoingText,
    navigation: navigation ?? this.navigation, composer: composer ?? this.composer,
    cardRadius: cardRadius ?? this.cardRadius,
    bubbleRadius: bubbleRadius ?? this.bubbleRadius,
    navRadius: navRadius ?? this.navRadius, spacing: spacing ?? this.spacing,
    surfaceOpacity: surfaceOpacity ?? this.surfaceOpacity,
    bubbleOpacity: bubbleOpacity ?? this.bubbleOpacity,
    blur: blur ?? this.blur, glowStrength: glowStrength ?? this.glowStrength,
    motionSpeed: motionSpeed ?? this.motionSpeed,
    glass: glass ?? this.glass, gradient: gradient ?? this.gradient,
    reduceEffects: reduceEffects ?? this.reduceEffects,
  );

  Map<String, dynamic> toJson() => {
    'version': 1, 'preset': preset.name, 'light': light,
    for (final e in colors.entries) e.key: e.value.toARGB32(),
    'cardRadius': cardRadius, 'bubbleRadius': bubbleRadius,
    'navRadius': navRadius, 'spacing': spacing,
    'surfaceOpacity': surfaceOpacity, 'bubbleOpacity': bubbleOpacity,
    'blur': blur, 'glowStrength': glowStrength, 'motionSpeed': motionSpeed,
    'glass': glass, 'gradient': gradient, 'reduceEffects': reduceEffects,
  };

  String exportJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory NebulaThemeProfile.fromJson(Map<String, dynamic> input) {
    if (input['version'] != 1) {
      throw const FormatException('Unsupported Nebula theme version');
    }
    if (input.length > 50) {
      throw const FormatException('Theme document is too large');
    }
    final preset = NebulaThemePreset.values.firstWhere(
      (item) => item.name == input['preset'],
      orElse: () => NebulaThemePreset.custom,
    );
    final base = fromPreset(preset == NebulaThemePreset.custom
        ? NebulaThemePreset.nebula : preset);
    Color c(String name) {
      final value = input[name];
      return value is int && value >= 0 && value <= 0xFFFFFFFF
          ? Color(value) : base.colorFor(name);
    }
    double number(String name, double lo, double hi, double fallback) {
      final value = input[name];
      if (value is! num || !value.isFinite) return fallback;
      return value.toDouble().clamp(lo, hi).toDouble();
    }
    bool flag(String name, bool fallback) => input[name] is bool
        ? input[name] as bool : fallback;
    return NebulaThemeProfile(
      preset: preset, light: flag('light', base.light),
      canvas: c('canvas'), panel: c('panel'), raised: c('raised'),
      accent: c('accent'), glow: c('glow'), border: c('border'),
      foreground: c('foreground'), muted: c('muted'),
      incoming: c('incoming'), outgoing: c('outgoing'),
      incomingText: c('incomingText'), outgoingText: c('outgoingText'),
      navigation: c('navigation'), composer: c('composer'),
      cardRadius: number('cardRadius', 4, 48, base.cardRadius),
      bubbleRadius: number('bubbleRadius', 2, 40, base.bubbleRadius),
      navRadius: number('navRadius', 6, 48, base.navRadius),
      spacing: number('spacing', .75, 1.5, base.spacing),
      surfaceOpacity: number('surfaceOpacity', .25, 1, base.surfaceOpacity),
      bubbleOpacity: number('bubbleOpacity', .35, 1, base.bubbleOpacity),
      blur: number('blur', 0, 35, base.blur),
      glowStrength: number('glowStrength', 0, 1, base.glowStrength),
      motionSpeed: number('motionSpeed', .5, 2, base.motionSpeed),
      glass: flag('glass', base.glass), gradient: flag('gradient', base.gradient),
      reduceEffects: flag('reduceEffects', base.reduceEffects),
    );
  }

  static NebulaThemeProfile parse(String json) {
    if (json.length > 12000) throw const FormatException('Theme too large');
    final decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Theme must be a JSON object');
    }
    return NebulaThemeProfile.fromJson(decoded);
  }
}

class NebulaThemeConfig {
  NebulaThemeConfig._();
  static const key = 'libenet_nebula_theme_v1';
  static const savedKey = 'libenet_nebula_theme_saved_v1';
  static final current = ValueNotifier<NebulaThemeProfile>(
    NebulaThemeProfile.fromPreset(NebulaThemePreset.nebula));
  // Older installations must retain their Appearance/Accent settings until
  // the user explicitly chooses or imports a Theme Studio profile.
  static final active = ValueNotifier<bool>(false);

  static void preview(NebulaThemeProfile value) {
    current.value = value;
    active.value = true;
  }

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return;
    try {
      current.value = NebulaThemeProfile.parse(raw);
      active.value = true;
    } on FormatException {
      active.value = false;
    } catch (_) {
      active.value = false;
    }
  }

  static Future<void> _writes = Future<void>.value();

  static Future<void> save(NebulaThemeProfile value) {
    // Update the UI immediately; serialize persistence to avoid stale writes
    // winning when a user edits rapidly or navigates away during a save.
    preview(value);
    final encoded = value.exportJson();
    _writes = _writes.catchError((Object _) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, encoded);
    });
    return _writes;
  }

  static Future<Map<String, NebulaThemeProfile>> savedThemes() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = prefs.getString(savedKey);
      if (raw == null) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      final themes = <String, NebulaThemeProfile>{};
      for (final entry in decoded.entries.take(24)) {
        if (entry.value is! String) continue;
        try { themes[entry.key] = NebulaThemeProfile.parse(entry.value as String); }
        catch (_) { /* Skip a damaged theme, keep the others. */ }
      }
      return themes;
    } catch (_) { return {}; }
  }

  static Future<void> saveNamed(String name, NebulaThemeProfile profile) async {
    final title = name.trim();
    if (title.isEmpty || title.length > 36) {
      throw const FormatException('Название: от 1 до 36 символов');
    }
    final saved = await savedThemes();
    if (!saved.containsKey(title) && saved.length >= 24) {
      throw const FormatException('Не более 24 пользовательских тем');
    }
    saved[title] = profile;
    await _writeSaved(saved);
  }

  static Future<void> deleteNamed(String name) async {
    final saved = await savedThemes();
    saved.remove(name);
    await _writeSaved(saved);
  }

  static Future<void> _writeSaved(Map<String, NebulaThemeProfile> values) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(savedKey, jsonEncode(values.map(
      (key, value) => MapEntry(key, value.exportJson()))));
  }
}
