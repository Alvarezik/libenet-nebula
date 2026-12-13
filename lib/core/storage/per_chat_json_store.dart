import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'token_storage.dart';

abstract class PerChatJsonStore<T> {
  PerChatJsonStore({
    required String prefsKey,
    required T? Function(Object? raw) fromJson,
    required Object? Function(T value) toJson,
    bool secure = false,
  }) : _prefsKey = prefsKey,
       _fromJson = fromJson,
       _toJson = toJson,
       _secure = secure;

  final String _prefsKey;
  final bool _secure;
  String get _secureKey => 'nebula_secure_store_$_prefsKey';

  /// False if secure storage cannot persist. We never fall back to plaintext.
  final ValueNotifier<bool> securePersistenceAvailable = ValueNotifier(true);
  final T? Function(Object? raw) _fromJson;
  final Object? Function(T value) _toJson;

  final Map<String, T> _values = {};
  final ValueNotifier<int> revision = ValueNotifier(0);
  bool _loaded = false;
  Future<void> _pendingPersistence = Future<void>.value();

  String _buildKey(int accountId, int chatId) => '$accountId/$chatId';

  @protected
  Iterable<MapEntry<String, T>> get allEntries => _values.entries;

  @protected
  void onBeforeWrite(String key, T? previous, T? next) {}

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final legacy = _secure ? prefs.getString(_prefsKey) : null;
    String? raw;
    if (_secure) {
      try {
        raw = await TokenStorage.readSecure(_secureKey);
      } catch (_) {
        securePersistenceAvailable.value = false;
      }
      if (raw == null && legacy != null) {
        // Migrate drafts from the old plaintext preferences. The legacy
        // record is removed even when keychain storage is unavailable.
        raw = legacy;
        try {
          await TokenStorage.writeSecure(_secureKey, legacy);
        } catch (_) {
          securePersistenceAvailable.value = false;
        }
      }
      if (legacy != null) await prefs.remove(_prefsKey);
    } else {
      raw = prefs.getString(_prefsKey);
    }
    if (raw != null) {
      try {
        final map = jsonDecode(raw);
        if (map is Map) {
          map.forEach((k, v) {
            if (k is! String) return;
            final value = _fromJson(v);
            if (value != null) _values[k] = value;
          });
        }
      } catch (_) {
        // Corrupted local state is ignored, never sent to a server.
      }
    }
    _loaded = true;
  }

  @protected
  T? read(int accountId, int chatId) {
    if (accountId == 0) return null;
    return _values[_buildKey(accountId, chatId)];
  }

  @protected
  Future<void> write(int accountId, int chatId, T? value) async {
    if (accountId == 0) return;
    final key = _buildKey(accountId, chatId);
    final previous = _values[key];
    onBeforeWrite(key, previous, value);
    if (value == null) {
      if (previous == null) return;
      _values.remove(key);
    } else {
      _values[key] = value;
    }
    revision.value++;
    await _persistSnapshot();
  }

  /// Erase account-specific drafts, archive flags, encryption preferences and
  /// wallpapers without touching another signed-in account's data.
  Future<void> clearAccount(int accountId) async {
    if (accountId <= 0) return;
    await load();
    final prefix = '$accountId/';
    final keys = _values.keys.where((key) => key.startsWith(prefix)).toList();
    if (keys.isEmpty) return;
    for (final key in keys) {
      final previous = _values.remove(key);
      onBeforeWrite(key, previous, null);
    }
    revision.value++;
    await _persistSnapshot();
  }

  /// Serialize persistence: concurrent writes must not restore an older draft.
  Future<void> _persistSnapshot() {
    final serializable = <String, dynamic>{};
    _values.forEach((k, v) => serializable[k] = _toJson(v));
    final snapshot = jsonEncode(serializable);
    final operation = _pendingPersistence
        .catchError((Object _) {})
        .then<void>((_) => _saveSnapshot(snapshot));
    _pendingPersistence = operation;
    return operation;
  }

  Future<void> _saveSnapshot(String snapshot) async {
    if (_secure) {
      try {
        await TokenStorage.writeSecure(_secureKey, snapshot);
        securePersistenceAvailable.value = true;
      } catch (_) {
        // Keep the draft in memory, never in a plaintext fallback store.
        securePersistenceAvailable.value = false;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } else {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, snapshot);
    }
  }
}
