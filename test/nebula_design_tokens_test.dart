import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/frontend/design/nebula_components.dart';
import 'package:libenet_nebula/frontend/design/nebula_design_tokens.dart';

void main() {
  test('Nebula tokens have distinct dark and light foregrounds', () {
    final dark = NebulaDesignTokens.dark();
    final light = NebulaDesignTokens.light();
    expect(dark.foreground, isNot(light.foreground));
    expect(dark.background, isNot(light.background));
    expect(dark.copyWith(accent: Colors.red).accent, Colors.red);
    expect(dark.lerp(light, 1).background, light.background);
  });

  testWidgets('Feature card exposes its action and text', (tester) async {
    var presses = 0;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(extensions: [NebulaDesignTokens.dark()]),
      home: Scaffold(body: Center(child: SizedBox(
        width: 300, height: 180,
        child: NebulaFeatureCard(
          icon: Icons.security,
          title: 'Privacy Monitor',
          description: 'Состояние разрешений',
          onTap: () => presses++,
        ),
      ))),
    ));
    expect(find.text('Privacy Monitor'), findsOneWidget);
    await tester.tap(find.text('Privacy Monitor'));
    expect(presses, 1);
  });
}
