import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/config/nebula_theme_config.dart';
import 'package:libenet_nebula/frontend/design/nebula_design_tokens.dart';
import 'package:libenet_nebula/frontend/design/nebula_scoped_chat_theme.dart';

void main() {
  test('per-chat theme changes only a derived ThemeData', () {
    final base = ThemeData(colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.blue, brightness: Brightness.dark));
    final originalColor = base.colorScheme.primary;
    final profile = NebulaThemeProfile.fromPreset(NebulaThemePreset.aurora);
    final scoped = NebulaScopedChatTheme.apply(base, profile);
    expect(scoped.colorScheme.primary, profile.accent);
    expect(scoped.colorScheme.surface, profile.canvas);
    expect(scoped.extension<NebulaDesignTokens>()?.outgoing, profile.outgoing);
    expect(scoped.extension<NebulaDesignTokens>()?.incoming, profile.incoming);
    expect(base.colorScheme.primary, originalColor,
      reason: 'Other chats must retain the original Material theme.');
    expect(base.extension<NebulaDesignTokens>(), isNull);
  });

  test('chat themes preserve the entire snapshot across a JSON roundtrip', () {
    final profile = NebulaThemeProfile.fromPreset(NebulaThemePreset.rose)
      .copyWith(glass: true, bubbleOpacity: 0.72, bubbleRadius: 23);
    final copy = NebulaThemeProfile.parse(profile.exportJson());
    expect(copy.glass, true);
    expect(copy.bubbleOpacity, closeTo(0.72, 0.00001));
    expect(copy.bubbleRadius, 23);
    expect(copy.outgoing, profile.outgoing);
  });

  testWidgets('Theme scoped to one branch does not affect its sibling',
      (tester) async {
    final base = ThemeData(colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.red));
    final profile = NebulaThemeProfile.fromPreset(NebulaThemePreset.arctic);
    await tester.pumpWidget(MaterialApp(theme: base, home: Scaffold(body: Row(children: [
      Expanded(child: Builder(builder: (context) => Text('outside:${Theme.of(context).colorScheme.primary.toARGB32()}'))),
      Expanded(child: Theme(data: NebulaScopedChatTheme.apply(base, profile),
        child: Builder(builder: (context) => Text('inside:${Theme.of(context).colorScheme.primary.toARGB32()}')))),
    ]))));
    expect(find.text('inside:${profile.accent.toARGB32()}'), findsOneWidget);
    expect(find.text('outside:${base.colorScheme.primary.toARGB32()}'), findsOneWidget);
  });
}
