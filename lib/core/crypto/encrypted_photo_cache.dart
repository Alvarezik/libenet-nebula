import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../storage/chat_encryption_store.dart';
import '../storage/account_data_scope.dart';
import '../utils/download_progress.dart';
import '../utils/logger.dart';
import '../utils/media_cache.dart';
import 'chat_crypto_service.dart';
import 'encrypted_photo.dart';

typedef EncryptedPhotoUrlLoader = Future<String?> Function();

enum EncryptedPhotoStatus { plain, decrypted, wrongKey, locked }

@immutable
class EncryptedPhotoView {
  final File? file;
  final EncryptedPhotoStatus status;

  const EncryptedPhotoView.plain()
    : file = null,
      status = EncryptedPhotoStatus.plain;

  const EncryptedPhotoView.decrypted(File this.file)
    : status = EncryptedPhotoStatus.decrypted;

  const EncryptedPhotoView.wrongKey()
    : file = null,
      status = EncryptedPhotoStatus.wrongKey;

  const EncryptedPhotoView.locked()
    : file = null,
      status = EncryptedPhotoStatus.locked;

  bool get isDecrypted => status == EncryptedPhotoStatus.decrypted;
}

class _AutoRequest {
  final int accountId;
  final int chatId;
  final String cacheName;
  final EncryptedPhotoUrlLoader urlLoader;
  final int size;

  const _AutoRequest({
    required this.accountId,
    required this.chatId,
    required this.cacheName,
    required this.urlLoader,
    required this.size,
  });
}

class EncryptedPhotoCache {
  EncryptedPhotoCache._() {
    ChatEncryptionStore.instance.revision.addListener(clear);
  }

  static final EncryptedPhotoCache instance = EncryptedPhotoCache._();

  static const int _maxEntries = 200;
  static const int _maxAutoBytes = 32 * 1024 * 1024;
  static const int _maxConcurrentAuto = 3;

  final LinkedHashMap<String, ValueNotifier<EncryptedPhotoView?>> _entries =
      LinkedHashMap();
  final Map<String, Future<EncryptedPhotoView>> _inFlight = {};
  final Queue<_AutoRequest> _queue = Queue();
  final Set<String> _queued = {};
  int _running = 0;
  int _generation = 0;

  static String _key(int accountId, String cacheName) =>
      '$accountId:$cacheName';

  ValueListenable<EncryptedPhotoView?> listenableFor(String cacheName) =>
      _entryFor(_key(AccountDataScope.requireAccountId(), cacheName));

  ValueNotifier<EncryptedPhotoView?> _entryFor(String cacheName) =>
      _entries[cacheName] ??= ValueNotifier<EncryptedPhotoView?>(null);

  void _evictStale(String keep) {
    while (_entries.length > _maxEntries) {
      final oldest = _entries.keys.first;
      if (oldest == keep) break;
      _entries.remove(oldest);
    }
  }

  void request({
    required int accountId,
    required int chatId,
    required String cacheName,
    required EncryptedPhotoUrlLoader urlLoader,
    required int size,
  }) {
    if (AccountDataScope.activeId != accountId) return;
    if (!ChatCryptoService.instance.isEnabled(accountId, chatId)) return;
    final key = _key(accountId, cacheName);
    if (_entryFor(key).value != null) return;
    if (_inFlight.containsKey(key)) return;
    if (!_queued.add(key)) return;
    _evictStale(key);
    _queue.add(
      _AutoRequest(
        accountId: accountId,
        chatId: chatId,
        cacheName: cacheName,
        urlLoader: urlLoader,
        size: size,
      ),
    );
    _pump();
  }

  Future<EncryptedPhotoView> resolve({
    required int accountId,
    required int chatId,
    required String cacheName,
    required EncryptedPhotoUrlLoader urlLoader,
  }) {
    if (AccountDataScope.activeId != accountId) {
      return Future.value(const EncryptedPhotoView.locked());
    }
    final key = _key(accountId, cacheName);
    final known = _entryFor(key).value;
    if (known != null && known.status != EncryptedPhotoStatus.locked) {
      return Future.value(known);
    }
    _dequeue(key);
    return _start(accountId, chatId, cacheName, urlLoader, null);
  }

  void clear() {
    _generation++;
    _queue.clear();
    _queued.clear();
    for (final entry in _entries.values) {
      entry.value = null;
    }
  }

  void _dequeue(String key) {
    if (!_queued.remove(key)) return;
    _queue.removeWhere(
      (request) => _key(request.accountId, request.cacheName) == key,
    );
  }

  void _pump() {
    while (_running < _maxConcurrentAuto && _queue.isNotEmpty) {
      final next = _queue.removeLast();
      _queued.remove(_key(next.accountId, next.cacheName));
      _running++;
      final done = _start(
        next.accountId,
        next.chatId,
        next.cacheName,
        next.urlLoader,
        next.size,
      );
      unawaited(
        done.whenComplete(() {
          _running--;
          _pump();
        }),
      );
    }
  }

  Future<EncryptedPhotoView> _start(
    int accountId,
    int chatId,
    String cacheName,
    EncryptedPhotoUrlLoader urlLoader,
    int? autoSize,
  ) {
    final key = _key(accountId, cacheName);
    final running = _inFlight[key];
    if (running != null) return running;
    final generation = _generation;
    final accountRevision = AccountDataScope.revision;
    final future = _resolve(
      accountId, chatId, cacheName, urlLoader, autoSize,
      generation, accountRevision,
    );
    _inFlight[key] = future;
    unawaited(future.whenComplete(() {
      if (identical(_inFlight[key], future)) _inFlight.remove(key);
    }));
    return future;
  }

  Future<EncryptedPhotoView> _resolve(
    int accountId,
    int chatId,
    String cacheName,
    EncryptedPhotoUrlLoader urlLoader,
    int? autoSize,
    int generation,
    int accountRevision,
  ) async {
    if (AccountDataScope.activeId != accountId) {
      return const EncryptedPhotoView.locked();
    }
    EncryptedPhotoView view;
    try {
      view = await _decrypt(accountId, chatId, cacheName, urlLoader, autoSize);
    } catch (e) {
      logger.w('encrypted preview $cacheName: $e');
      view = const EncryptedPhotoView.locked();
    }
    // A previous session may finish decrypting after logout/account switch.
    if (generation != _generation ||
        accountRevision != AccountDataScope.revision ||
        AccountDataScope.activeId != accountId) {
      return const EncryptedPhotoView.locked();
    }
    _entryFor(_key(accountId, cacheName)).value = view;
    return view;
  }

  Future<EncryptedPhotoView> _decrypt(
    int accountId,
    int chatId,
    String cacheName,
    EncryptedPhotoUrlLoader urlLoader,
    int? autoSize,
  ) async {
    if (AccountDataScope.activeId != accountId) {
      return const EncryptedPhotoView.locked();
    }
    final ready = await MediaCache.existingForAccount(
      accountId, decryptedCacheName(cacheName),
    );
    if (ready != null) return EncryptedPhotoView.decrypted(ready);

    if (AccountDataScope.activeId != accountId) {
      return const EncryptedPhotoView.locked();
    }
    var encrypted = await MediaCache.existingForAccount(accountId, cacheName);
    if (encrypted == null) {
      if (autoSize != null && autoSize > _maxAutoBytes) {
        return const EncryptedPhotoView.locked();
      }
      if (AccountDataScope.activeId != accountId) {
        return const EncryptedPhotoView.locked();
      }
      encrypted = await _download(accountId, cacheName, urlLoader);
    }
    if (encrypted == null) return const EncryptedPhotoView.locked();

    if (!await ChatCryptoService.instance.looksEncryptedImage(encrypted.path)) {
      return const EncryptedPhotoView.plain();
    }

    if (AccountDataScope.activeId != accountId) {
      return const EncryptedPhotoView.locked();
    }
    final result = await openEncryptedPhoto(
      accountId: accountId,
      chatId: chatId,
      encrypted: encrypted,
      cacheName: cacheName,
    );
    if (result.isOk) return EncryptedPhotoView.decrypted(result.file!);
    return result.failure == CryptoFailure.unavailable
        ? const EncryptedPhotoView.locked()
        : const EncryptedPhotoView.wrongKey();
  }

  Future<File?> _download(
    int accountId,
    String cacheName,
    EncryptedPhotoUrlLoader urlLoader,
  ) async {
    final url = await urlLoader();
    if (url == null || url.isEmpty ||
        AccountDataScope.activeId != accountId) {
      return null;
    }
    MediaDownloadProgress.set(cacheName, 0);
    try {
      return await MediaCache.getOrDownloadForAccount(
        accountId,
        cacheName,
        url,
        onProgress: (p) {
          if (AccountDataScope.activeId == accountId) {
            MediaDownloadProgress.set(cacheName, p);
          }
        },
      );
    } finally {
      MediaDownloadProgress.set(cacheName, null);
    }
  }
}
