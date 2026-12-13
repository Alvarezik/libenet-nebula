import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/calls/nebula_ice_policy.dart';

void main() {
  test('relay privacy policy does not silently fall back to all candidates', () {
    expect(NebulaIcePolicy.mode(true), 'relay');
    expect(NebulaIcePolicy.mode(false), 'all');
    expect(NebulaIcePolicy.containsTurn([{'urls': 'stun:stun.example:3478'}]), isFalse);
    expect(NebulaIcePolicy.containsTurn([{'urls': ['stun:a', 'turns:relay.example']}]), isTrue);
    expect(NebulaIcePolicy.containsTurn([]), isFalse);
  });
}
