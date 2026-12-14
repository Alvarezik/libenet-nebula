import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/config/libenet_palette.dart';

void main() {
  test('dark brand scheme uses cyan, near-black and legible ice text', () {
    final base = ColorScheme.fromSeed(
      seedColor: LibeNetPalette.cyan,
      brightness: Brightness.dark,
    );
    final scheme = LibeNetPalette.darkScheme(base, accent: LibeNetPalette.cyan);
    expect(scheme.primary, LibeNetPalette.cyan);
    expect(scheme.surface, LibeNetPalette.voidBlack);
    expect(scheme.onSurface, LibeNetPalette.ice);
    expect(scheme.onPrimary, LibeNetPalette.ink);
    expect(scheme.surfaceContainerLow, LibeNetPalette.midnight);
  });

  test('AMOLED mode darkens without changing foreground contrast', () {
    final base = ColorScheme.fromSeed(
      seedColor: LibeNetPalette.cyan,
      brightness: Brightness.dark,
    );
    final scheme = LibeNetPalette.darkScheme(
      base,
      amoled: true,
      accent: LibeNetPalette.cyan,
    );
    expect(scheme.surface, Colors.black);
    expect(scheme.onSurface, LibeNetPalette.ice);
  });

  test('explicit accent selection survives the dark theme transformation', () {
    final base = ColorScheme.fromSeed(
      seedColor: Colors.blue,
      brightness: Brightness.dark,
    );
    final scheme = LibeNetPalette.darkScheme(base, accent: Colors.blue);
    expect(scheme.primary, Colors.blue);
  });

  test('readableOn guarantees WCAG AA contrast against dark background', () {
    final adjusted = LibeNetPalette.readableOn(
      const Color(0xFF1A252B),
      LibeNetPalette.voidBlack,
    );
    final l1 = adjusted.computeLuminance();
    final l2 = LibeNetPalette.voidBlack.computeLuminance();
    final ratio = (l1 > l2) ? (l1 + 0.05) / (l2 + 0.05) : (l2 + 0.05) / (l1 + 0.05);
    expect(ratio, greaterThanOrEqualTo(4.5));
  });
}
