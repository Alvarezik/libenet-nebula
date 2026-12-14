import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:libenet_nebula/core/config/nebula_theme_config.dart';
import 'package:libenet_nebula/frontend/design/nebula_design_tokens.dart';
import 'package:libenet_nebula/frontend/screens/profile/nebula_theme_studio_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NebulaThemeConfig.current.value =
        NebulaThemeProfile.fromPreset(NebulaThemePreset.nebula);
  });

  test('Nebula baseline has restrained surfaces and optional effects', () {
    final base = NebulaThemeProfile.fromPreset(NebulaThemePreset.nebula);
    final glass = NebulaThemeProfile.fromPreset(NebulaThemePreset.liquidGlass);
    expect(base.glass, isFalse);
    expect(base.gradient, isFalse);
    expect(base.glowStrength, 0);
    expect(base.cardRadius, 14);
    expect(glass.glass, isTrue);
  });

  test('eight distinct presets are provided', () {
    final presets = NebulaThemePreset.values
        .where((preset) => preset != NebulaThemePreset.custom).toList();
    expect(presets.length, 8);
    final colors = presets.map((p) =>
        NebulaThemeProfile.fromPreset(p).canvas.toARGB32()).toSet();
    expect(colors.length, greaterThanOrEqualTo(6));
    expect(NebulaThemeProfile.fromPreset(NebulaThemePreset.liquidGlass).glass,
        isTrue);
  });

  test('theme profile roundtrips every editable color and geometry', () {
    final p = NebulaThemeProfile.fromPreset(NebulaThemePreset.aurora)
        .withColor('outgoing', const Color(0xFF112233))
        .copyWith(cardRadius: 42, bubbleOpacity: .64,
            navRadius: 29, glowStrength: .8, glass: true);
    final roundtrip = NebulaThemeProfile.parse(p.exportJson());
    expect(roundtrip.outgoing, const Color(0xFF112233));
    expect(roundtrip.cardRadius, 42);
    expect(roundtrip.bubbleOpacity, .64);
    expect(roundtrip.navRadius, 29);
    expect(roundtrip.glowStrength, .8);
    expect(roundtrip.glass, isTrue);
    expect(roundtrip.preset, NebulaThemePreset.custom);
  });

  test('malformed imports are rejected and extremes clamped', () {
    expect(() => NebulaThemeProfile.parse('{bad json'), throwsFormatException);
    expect(() => NebulaThemeProfile.parse('{"version":99}'),
      throwsFormatException);
    final input = NebulaThemeProfile.fromPreset(NebulaThemePreset.nebula)
        .toJson();
    input['blur'] = 10000.0;
    input['surfaceOpacity'] = -.5;
    final safe = NebulaThemeProfile.fromJson(input);
    expect(safe.blur, 35);
    expect(safe.surfaceOpacity, .25);
  });

  test('local profile and named presets persist independently', () async {
    final p = NebulaThemeProfile.fromPreset(NebulaThemePreset.arctic);
    await NebulaThemeConfig.save(p);
    await NebulaThemeConfig.saveNamed('Ice', p);
    NebulaThemeConfig.current.value =
        NebulaThemeProfile.fromPreset(NebulaThemePreset.nebula);
    await NebulaThemeConfig.load();
    expect(NebulaThemeConfig.current.value.preset, NebulaThemePreset.arctic);
    expect((await NebulaThemeConfig.savedThemes())['Ice']?.light, isTrue);
    await NebulaThemeConfig.deleteNamed('Ice');
    expect(await NebulaThemeConfig.savedThemes(), isEmpty);
  });

  testWidgets('theme studio renders the preview, presets and editor',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: NebulaThemeStudioScreen()));
    await tester.pump();
    expect(find.text('Nebula Theme Studio'), findsOneWidget);
    expect(find.text('Коллекция'), findsOneWidget);
    expect(find.text('Liquid Glass'), findsWidgets);
    await tester.dragFrom(const Offset(10, 500), const Offset(0, -350));
    await tester.pump();
    expect(find.text('Цвета'), findsOneWidget);
  });

  testWidgets('design extension exposes independent chat and nav colors',
      (tester) async {
    final theme = NebulaThemeProfile.fromPreset(NebulaThemePreset.sunset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(extensions: [NebulaDesignTokens.fromProfile(theme)]),
      home: Builder(builder: (context) {
        final t = NebulaDesignTokens.of(context);
        return Text('${t.incoming.toARGB32()}-${t.outgoing.toARGB32()}-'
          '${t.navigation.toARGB32()}');
      }),
    ));
    expect(find.textContaining('${theme.incoming.toARGB32()}'), findsOneWidget);
    expect(theme.incoming, isNot(theme.outgoing));
  });
}
