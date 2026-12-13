import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/modules/nebula_modules.dart';

void main() {
  test('all eight tools registered once', () {
    final catalog = NebulaModules.catalog;
    expect(catalog.length, 8);
    expect(catalog.map((m) => m.id).toSet().length, 8);
    for (final item in catalog) {
      expect(item.title, isNotEmpty);
      expect(item.description, isNotEmpty);
      expect(NebulaModules.info(item.id).title, item.title);
    }
  });
}
