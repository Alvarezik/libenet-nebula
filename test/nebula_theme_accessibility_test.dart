import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/config/nebula_theme_config.dart';
import 'package:libenet_nebula/core/config/nebula_theme_accessibility.dart';

void main() {
  test('WCAG contrast is symmetric and uses luminance', () {
    expect(NebulaThemeAccessibility.contrast(Colors.black, Colors.white),
      closeTo(21, 0.001));
    expect(NebulaThemeAccessibility.contrast(Colors.white, Colors.black),
      closeTo(21, 0.001));
  });

  test('one tap repair fixes unreadable incoming/outgoing text', () {
    final base = NebulaThemeProfile.fromPreset(NebulaThemePreset.nebula);
    final broken = base.copyWith(
      incoming: Colors.black, incomingText: Colors.black,
      outgoing: Colors.white, outgoingText: Colors.white,
      foreground: base.canvas,
    );
    expect(NebulaThemeAccessibility.failures(broken), isNotEmpty);
    final repaired = NebulaThemeAccessibility.repair(broken);
    expect(repaired.incomingText, Colors.white);
    expect(repaired.outgoingText, Colors.black);
    expect(NebulaThemeAccessibility.contrast(
      repaired.incomingText, repaired.incoming), greaterThanOrEqualTo(4.5));
    expect(NebulaThemeAccessibility.contrast(
      repaired.outgoingText, repaired.outgoing), greaterThanOrEqualTo(4.5));
    expect(repaired.accent, broken.accent,
      reason: 'Readability repair must preserve the chosen brand accent');
  });

  test('repair does not overwrite an already readable theme', () {
    final theme = NebulaThemeProfile.fromPreset(NebulaThemePreset.nebula);
    if (NebulaThemeAccessibility.failures(theme).isEmpty) {
      expect(identical(NebulaThemeAccessibility.repair(theme), theme), true);
    }
  });
}
