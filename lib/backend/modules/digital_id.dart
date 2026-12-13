import 'dart:io';
import 'dart:math';


import 'package:device_info_plus/device_info_plus.dart';

import '../../core/storage/app_database.dart';
import '../../core/storage/token_storage.dart';
import '../../models/digital_id.dart';
import 'webapp.dart';

class DigitalIdException implements Exception {
  final String code;
  final String message;
  final int? statusCode;

  const DigitalIdException(this.code, this.message, {this.statusCode});

  bool get isUnauthorized => code == 'UNAUTHORIZED';
  bool get isNoGosuslugiLink => code == 'NO_GOSUSLUGI_LINK';

  @override
  String toString() => message;
}

class DigitalIdModule {
  static const String _deviceIdKey = 'digital_id_device_id';
  static const String _tokenKey = 'digital_id_biometry_token';

  final WebAppModule _webApp;

  String? _deviceId;

  DigitalIdModule(this._webApp);

  Future<String> deviceId() async {
    // Тот же device_id, что уходит в handshake (опкод 6) — иначе сервер вернёт
    // device_mismatch. Сессия обычно уже поднята к моменту открытия Цифрового ID.
    final session = _webApp.sessionDeviceId;
    if (session != null && session.isNotEmpty) return session;
    if (_deviceId != null) return _deviceId!;
    final accountId = await TokenStorage.getActiveAccountId();
    if (accountId != null) {
      final stored = await AppDatabase.getSyncValue(accountId, _deviceIdKey);
      if (stored != null && stored.isNotEmpty) {
        _deviceId = stored;
        return stored;
      }
    }
    final generated = await _generateDeviceId();
    if (accountId != null) {
      await AppDatabase.setSyncValue(accountId, _deviceIdKey, generated);
    }
    _deviceId = generated;
    return generated;
  }

  Future<String> _generateDeviceId() async {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    try {
      final info = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final android = await info.androidInfo;
        return '${android.id}_$hex';
      }
    } catch (_) {}
    return hex;
  }

  /// Digital ID's private REST API is not public Open Client API.
  /// Do not masquerade as the official MAX app to request identity documents.
  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    bool retry = true,
  }) async {
    throw const DigitalIdException(
      'OFFICIAL_INTEGRATION_REQUIRED',
      'Доступ к нативному Цифровому ID требует официального разрешения MAX',
    );
  }

  Map _unwrapData(dynamic decoded) {
    if (decoded is Map && decoded['data'] is Map) {
      return decoded['data'] as Map;
    }
    return decoded is Map ? decoded : const {};
  }

  Future<DigitalIdBiometryStatus> biometryStatus() async {
    final decoded = await _send('GET', '/v2/digital-id/biometry-status');
    return DigitalIdBiometryStatus.fromMap(_unwrapData(decoded));
  }

  Future<String> createBiometryToken({
    required String deviceId,
    String? photoHash,
  }) async {
    final decoded = await _send(
      'POST',
      '/v3/digital-id/create-biometry-token',
      body: {'device_id': deviceId, 'photo_hash': ?photoHash},
    );
    return _unwrapData(decoded)['token'] as String? ?? '';
  }

  Future<String> refreshUserDocs(String token) async {
    final decoded = await _send(
      'POST',
      '/v3/digital-id/refresh-user-docs',
      body: {'token': token},
    );
    return _unwrapData(decoded)['state'] as String? ?? '';
  }

  Future<DigitalIdUserDocs?> getUserDocs(String state) async {
    final decoded = await _send(
      'POST',
      '/v2/digital-id/get-user-docs',
      body: {'state': state},
    );
    if (decoded is Map && decoded['status'] == 'done') {
      final data = decoded['data'];
      if (data is Map) return DigitalIdUserDocs.fromMap(data);
    }
    return null;
  }

  Future<DigitalIdEsiaLink> createEsiaLink() async {
    final decoded = await _send('GET', '/v2/digital-id/create-esia-link');
    return DigitalIdEsiaLink.fromMap(decoded is Map ? decoded : const {});
  }

  Future<DigitalIdVerification> verifyPhoto({
    required String deviceId,
    String? photoHash,
  }) async {
    final decoded = await _send(
      'POST',
      '/digital-id-verify-photo',
      body: {'device_id': deviceId, 'photo_hash': ?photoHash},
    );
    final status = decoded is Map ? decoded['status'] as String? : null;
    return DigitalIdVerification.fromValue(status);
  }

  Future<bool> shadowMode(String deviceId) async {
    try {
      final decoded = await _send(
        'POST',
        '/v3/digital-id/shadow-mode',
        body: {'device_id': deviceId},
      );
      return _unwrapData(decoded)['shadow_mode'] == true;
    } on DigitalIdException catch (e) {
      if (e.statusCode == 404) return false;
      rethrow;
    }
  }

  Future<void> updateGuHashes() async {
    await _send('POST', '/v2/digital-id/update-gu-hashes', body: const {});
  }

  Future<DigitalIdUniversalQr> userQr(String token) async {
    final decoded = await _send(
      'POST',
      '/v3/digital-id/user-qr',
      body: {'token': token},
    );
    return DigitalIdUniversalQr.fromMap(_unwrapData(decoded));
  }

  Future<DigitalIdQr> generateQr({
    required String photo,
    required String token,
    required DigitalIdQrType qrType,
    String? kidAct,
  }) async {
    final decoded = await _send(
      'POST',
      '/v3/digital-id/generate-qr',
      body: {
        'photo': photo,
        'token': token,
        'qr_type': qrType.code,
        'kid_act': ?kidAct,
      },
    );
    return DigitalIdQr.fromMap(_unwrapData(decoded));
  }

  Future<List<DigitalIdAcmsCard>> getCardsList({
    String? passStatus,
    String? inn,
  }) async {
    final query = <String, String>{'pass_status': ?passStatus, 'inn': ?inn};
    final suffix = query.isEmpty ? '' : '?${Uri(queryParameters: query).query}';
    final decoded = await _send('GET', '/v2/digital-id/get-cards-list$suffix');
    final cards = _unwrapData(decoded)['acms_cards'];
    if (cards is! List) return const [];
    return cards
        .whereType<Map>()
        .map(DigitalIdAcmsCard.fromMap)
        .toList(growable: false);
  }

  Future<void> activateAcms({required String id, required String inn}) async {
    await _send(
      'POST',
      '/v2/digital-id/activate-acms',
      body: {'id': id, 'inn': inn, 'pass_status': 'active'},
    );
  }

  Future<void> createLiteProfile(String deviceId) async {
    await _send(
      'POST',
      '/v2/digital-id/create-lite-profile',
      body: {'device_id': deviceId},
    );
  }

  Future<void> deleteProfile() async {
    await _send('DELETE', '/v3/digital-id/delete-profile');
    final accountId = await TokenStorage.getActiveAccountId();
    if (accountId != null) {
      await TokenStorage.deleteSecure('${_tokenKey}_$accountId');
      await AppDatabase.setSyncValue(accountId, _tokenKey, '');
    }
  }

  Future<String?> _storedToken() async {
    final accountId = await TokenStorage.getActiveAccountId();
    if (accountId == null) return null;
    final secureKey = '${_tokenKey}_$accountId';
    final secured = await TokenStorage.readSecure(secureKey);
    if (secured != null && secured.isNotEmpty) return secured;

    final legacy = await AppDatabase.getSyncValue(accountId, _tokenKey);
    if (legacy != null && legacy.isNotEmpty) {
      await TokenStorage.writeSecure(secureKey, legacy);
      await AppDatabase.setSyncValue(accountId, _tokenKey, '');
      return legacy;
    }
    return null;
  }

  Future<void> _saveToken(String token) async {
    final accountId = await TokenStorage.getActiveAccountId();
    if (accountId != null) {
      await TokenStorage.writeSecure('${_tokenKey}_$accountId', token);
    }
  }

  Future<String> ensureBiometryToken({String? photoHash}) async {
    final existing = await _storedToken();
    if (existing != null) return existing;
    final id = await deviceId();
    final token = await createBiometryToken(deviceId: id, photoHash: photoHash);
    if (token.isNotEmpty) await _saveToken(token);
    return token;
  }

  Future<DigitalIdUserDocs?> loadDocuments({
    bool createIfMissing = false,
    int attempts = 5,
  }) async {
    var token = await _storedToken();
    if (token == null) {
      if (!createIfMissing) return null;
      final id = await deviceId();
      token = await createBiometryToken(deviceId: id);
      if (token.isEmpty) return null;
      await _saveToken(token);
    }
    final state = await refreshUserDocs(token);
    if (state.isEmpty) return null;
    for (var attempt = 0; attempt < attempts; attempt++) {
      final docs = await getUserDocs(state);
      if (docs != null) return docs;
      await Future.delayed(const Duration(seconds: 2));
    }
    return null;
  }

  /// This client has no approved native Mobile ID verifier. Untrusted URLs
  /// must not be fetched with identity-related tokens or user agents.
  Future<Map<String, dynamic>?> fetchMobileIdVerification(String url) async => null;

  void reset() {
    _deviceId = null;
  }
}
