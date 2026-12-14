import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/frontend/widgets/nebula_privacy_overlays.dart';
import 'package:libenet_nebula/frontend/widgets/nebula_startup_screen.dart';

void main() {
  testWidgets('NebulaStartupScreen renders branding on narrow viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: NebulaStartupScreen(statusText: 'Подключение…'),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('LibeNet Nebula'), findsOneWidget);
    expect(find.text('LibeNet Pulse'), findsOneWidget);
    expect(find.text('Подключение…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('NebulaSwitcherMask renders inside MaterialApp builder cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, _) => const NebulaSwitcherMask(),
        home: const SizedBox.shrink(),
      ),
    );
    await tester.pump();

    expect(find.text('LibeNet Nebula'), findsOneWidget);
    expect(find.text('Экран скрыт для приватности'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
