import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/search/nebula_local_search.dart';

void main() {
  test('blank search and invalid account require no SQLite instance', () async {
    expect(await NebulaLocalSearch.find(accountId: 10, text: '   '), isEmpty);
    expect(await NebulaLocalSearch.find(accountId: -1, text: 'secret'), isEmpty);
  });
}
