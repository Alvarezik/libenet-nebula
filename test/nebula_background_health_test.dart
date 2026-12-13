import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/background/nebula_background_health.dart';

void main() {
  test('counts process events without sensitive content', () {
    final health = NebulaBackgroundHealth.instance;
    health.reset();
    health.sessionState('online');
    health.push(deletion: false);
    health.push(deletion: true);
    expect(health.pushCount, 2);
    expect(health.deletionCount, 1);
    expect(health.lastPush, isNotNull);
    health.reset();
    expect(health.pushCount, 0);
  });
}
