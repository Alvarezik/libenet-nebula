import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/privacy/nebula_app_lock.dart';

void main() {
  test('PIN key derivation matches PBKDF2-HMAC-SHA256 standard vector', () {
    final hash = derivePinKey({
      'pin': 'password',
      'salt': Uint8List.fromList(utf8.encode('salt')),
      'iterations': 1,
    });
    expect(hash.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
  });

  test('new PIN must remain opt-in', () {
    expect(NebulaAppLock.configured.value, isFalse);
    expect(NebulaAppLock.locked.value, isFalse);
  });
}
