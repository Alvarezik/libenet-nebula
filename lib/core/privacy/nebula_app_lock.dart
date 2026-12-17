import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../storage/token_storage.dart';

/// Local screen lock only. This is not MAX account 2FA and does not encrypt
/// the existing SQLite database. PIN verifier is stored in OS secure storage.
abstract final class NebulaAppLock {
  static const _storageKey = 'nebula_app_pin_pbkdf2_sha256_v1';
  // Presence only; never keep a PIN or its verifier in preferences.
  static const _enabledHintKey = 'nebula_app_pin_configured_v1';
  static const _iterations = 120000;

  static final ValueNotifier<bool> configured = ValueNotifier(false);
  static final ValueNotifier<bool> locked = ValueNotifier(false);
  static int _failedAttempts = 0;
  static DateTime? _retryAfter;
  static Timer? _lockTimer;

  static bool get coolingDown =>
      _retryAfter != null && DateTime.now().isBefore(_retryAfter!);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final previouslyEnabled = prefs.getBool(_enabledHintKey) ?? false;
    try {
      final saved = await TokenStorage.readSecure(_storageKey);
      // A missing secure verifier must not silently unlock an enabled PIN.
      configured.value = saved != null || previouslyEnabled;
      locked.value = configured.value;
    } catch (_) {
      // On a fresh installation, unsupported Keystore must not brick the app.
      // Once a PIN has been configured, a read failure remains fail-closed.
      configured.value = previouslyEnabled;
      locked.value = previouslyEnabled;
    }
  }

  static void lock() {
    _lockTimer?.cancel();
    _lockTimer = null;
    if (configured.value) locked.value = true;
  }

  static void scheduleLock({Duration grace = const Duration(seconds: 5)}) {
    if (!configured.value || locked.value) return;
    _lockTimer?.cancel();
    _lockTimer = Timer(grace, lock);
  }

  static void cancelScheduledLock() {
    _lockTimer?.cancel();
    _lockTimer = null;
  }

  static bool _validPin(String pin) =>
      pin.length >= 6 && pin.length <= 12 && RegExp(r'^\d+$').hasMatch(pin);

  static Future<void> enable(String pin) async {
    if (!_validPin(pin)) {
      throw const FormatException('PIN должен содержать от 6 до 12 цифр');
    }
    final rng = Random.secure();
    final salt = Uint8List.fromList(List<int>.generate(16, (_) => rng.nextInt(256)));
    final digest = await compute(derivePinKey, <String, dynamic>{
      'pin': pin,
      'salt': salt,
      'iterations': _iterations,
    });
    final verifier = 'v1:${base64Encode(salt)}:${base64Encode(digest)}';
    await TokenStorage.writeSecure(_storageKey, verifier);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledHintKey, true);
    _failedAttempts = 0;
    _retryAfter = null;
    configured.value = true;
    locked.value = false;
  }

  static Future<bool> verify(String pin) async {
    if (!_validPin(pin) || coolingDown) return false;
    try {
      final stored = await TokenStorage.readSecure(_storageKey);
      if (stored == null) return false;
      final parts = stored.split(':');
      if (parts.length != 3 || parts[0] != 'v1') return false;
      final salt = base64Decode(parts[1]);
      final expected = base64Decode(parts[2]);
      if (salt.length != 16 || expected.length != 32) return false;
      final actual = await compute(derivePinKey, <String, dynamic>{
        'pin': pin,
        'salt': Uint8List.fromList(salt),
        'iterations': _iterations,
      });
      var mismatch = 0;
      for (var i = 0; i < expected.length; i++) {
        mismatch |= expected[i] ^ actual[i];
      }
      if (mismatch == 0) {
        _failedAttempts = 0;
        _retryAfter = null;
        return true;
      }
    } catch (_) {
      // Keychain/Keystore failures must not bypass local access control.
      return false;
    }
    _failedAttempts++;
    if (_failedAttempts >= 5) {
      _retryAfter = DateTime.now().add(const Duration(seconds: 30));
      _failedAttempts = 0;
    }
    return false;
  }

  static Future<bool> unlock(String pin) async {
    if (!configured.value || !await verify(pin)) return false;
    locked.value = false;
    return true;
  }

  static Future<bool> disable(String pin) async {
    if (locked.value || !await verify(pin)) return false;
    await TokenStorage.deleteSecure(_storageKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledHintKey, false);
    configured.value = false;
    locked.value = false;
    return true;
  }
}

/// PBKDF2-HMAC-SHA256, one 32-byte block. Pure isolate-safe computation.
@visibleForTesting
Uint8List derivePinKey(Map<String, dynamic> args) {
  final pin = args['pin'] as String;
  final salt = args['salt'] as Uint8List;
  final iterations = args['iterations'] as int;
  final hmac = Hmac(sha256, utf8.encode(pin));
  final block = Uint8List.fromList([...salt, 0, 0, 0, 1]);
  var previous = Uint8List.fromList(hmac.convert(block).bytes);
  final output = Uint8List.fromList(previous);
  for (var round = 1; round < iterations; round++) {
    previous = Uint8List.fromList(hmac.convert(previous).bytes);
    for (var j = 0; j < output.length; j++) {
      output[j] ^= previous[j];
    }
  }
  return output;
}
