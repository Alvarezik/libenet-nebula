import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../config/app_media_cache.dart';
import '../storage/account_data_scope.dart';
import '../storage/app_instance.dart';
import '../privacy/media_url_policy.dart';

/// Downloaded media is private to the currently selected account.
///
/// The old flat cache had no account ID, so a reused attachment name could
/// serve another account's content.  We intentionally do NOT import that
/// untrusted legacy cache into any account. It is pruned on first use.
class MediaCache {
  static const int _maxDownloadBytes = 2 * 1024 * 1024 * 1024;
  static int get maxBytes => AppMediaCacheLimit.current.value;

  static final Map<int, Directory> _directories = {};
  static final Map<int, int> _knownSizes = {};
  static final Map<int, int> _epochs = {};
  static final Map<String, Future<File?>> _inFlight = {};
  static final Set<String> _present = {};
  static final Map<String, ValueNotifier<bool>> _presence = {};
  static final ValueNotifier<bool> _unscopedAbsent = ValueNotifier(false);
  static bool _legacyPruned = false;

  static int get _accountId => AccountDataScope.requireAccountId();
  static String _cacheKey(int accountId, String name) =>
      '$accountId:${_sanitize(name)}';

  static Future<Directory> _cacheDirFor(int accountId) async {
    final previous = _directories[accountId];
    if (previous != null) return previous;
    // Use OS cache storage rather than an iCloud/device-backed document dir.
    // Media can be re-downloaded and must not be included in device backups.
    final root = await getApplicationCacheDirectory();
    final base = Directory(p.join(root.path, 'media_cache${AppInstance.suffix}'));
    await base.create(recursive: true);

    if (!_legacyPruned) {
      _legacyPruned = true;
      try {
        final support = await getApplicationSupportDirectory();
        final legacy = Directory(
          p.join(support.path, 'media_cache${AppInstance.suffix}'),
        );
        // Never import potentially mixed-account, plaintext legacy media.
        if (legacy.path != base.path && await legacy.exists()) {
          await legacy.delete(recursive: true);
        }
        await for (final entity in base.list(followLinks: false)) {
          if (entity is File || entity is Link) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      } catch (_) {
        // No fallback to shared legacy data if cleanup fails.
      }
    }

    final accountDir = Directory(p.join(base.path, 'account_$accountId'));
    await accountDir.create(recursive: true);
    _directories[accountId] = accountDir;
    return accountDir;
  }

  static Future<File> _fileFor(int accountId, String name) async {
    final dir = await _cacheDirFor(accountId);
    return File(p.join(dir.path, _sanitize(name)));
  }

  /// Returns a path scoped to the currently active account. Throws if no
  /// account has been selected rather than falling back to a shared cache.
  static Future<File> fileFor(String name) => _fileFor(_accountId, name);

  /// Explicit account path for an async cryptographic operation which might
  /// finish after the user switches accounts.
  static Future<File> fileForAccount(int accountId, String name) {
    if (accountId <= 0) throw ArgumentError.value(accountId);
    return _fileFor(accountId, name);
  }


  /// Starts migrating away from the legacy unscoped media cache without
  /// waiting for the user to open a particular chat or attachment.
  static Future<void> ensureScopedCache() async {
    await _cacheDirFor(_accountId);
  }


  /// Ensures a late download from a previous login cannot enter the new
  /// account's recent-download history even if its async UI callback survives.
  static Future<bool> belongsToAccount(int accountId, File file) async {
    if (accountId <= 0) return false;
    final directory = await _cacheDirFor(accountId);
    return p.isWithin(
      p.normalize(directory.absolute.path),
      p.normalize(file.absolute.path),
    );
  }

  static Future<List<File>> files() async {
    final dir = await _cacheDirFor(_accountId);
    final result = <File>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File && !entity.path.endsWith('.part')) result.add(entity);
    }
    return result;
  }

  static Future<File?> _existing(int accountId, String name) async {
    final file = await _fileFor(accountId, name);
    if (await file.exists() && await file.length() > 0) {
      try {
        await file.setLastModified(DateTime.now());
      } catch (_) {}
      _markPresent(accountId, name, true);
      return file;
    }
    _markPresent(accountId, name, false);
    return null;
  }

  static Future<File?> existing(String name) => _existing(_accountId, name);

  /// Read an attachment only from the identity that originally requested it.
  /// Capturing an account ID avoids switching to a different account midway
  /// through an asynchronous encrypted-preview operation.
  static Future<File?> existingForAccount(int accountId, String name) async {
    if (accountId <= 0 || AccountDataScope.activeId != accountId) return null;
    final file = await _existing(accountId, name);
    if (AccountDataScope.activeId != accountId) return null;
    return file;
  }

  static Future<File?> getOrDownload(
    String name,
    String url, {
    void Function(double progress)? onProgress,
  }) async {
    final accountId = _accountId;
    return getOrDownloadForAccount(accountId, name, url, onProgress: onProgress);
  }

  /// Never silently retarget an attachment when the user changes accounts.
  static Future<File?> getOrDownloadForAccount(
    int accountId,
    String name,
    String url, {
    void Function(double progress)? onProgress,
  }) async {
    if (accountId <= 0 || AccountDataScope.activeId != accountId) return null;
    final cached = await _existing(accountId, name);
    if (AccountDataScope.activeId != accountId) return null;
    if (cached != null) return cached;
    final key = _cacheKey(accountId, name);
    final running = _inFlight[key];
    if (running != null) return running;
    final epoch = _epochs[accountId] ?? 0;
    final task = _download(accountId, name, url, epoch, (progress) {
      if (AccountDataScope.activeId == accountId) onProgress?.call(progress);
    });
    _inFlight[key] = task;
    try {
      return await task;
    } finally {
      if (identical(_inFlight[key], task)) _inFlight.remove(key);
    }
  }

  static bool _validUrl(Uri uri) => NebulaMediaUrlPolicy.allows(uri);

  /// HTTPS-only media retrieval, including redirects. Never silently follow a
  /// redirect to plaintext HTTP or to a URL carrying embedded credentials.
  static Future<HttpClientResponse?> _safeResponse(
    HttpClient client,
    Uri uri,
  ) async {
    final visited = <Uri>{};
    for (var hop = 0; hop < 6; hop++) {
      if (!_validUrl(uri) || !visited.add(uri)) return null;
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 20));
      request.followRedirects = false;
      final response = await request.close().timeout(const Duration(seconds: 30));
      if (const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (location == null) return null;
        uri = uri.resolve(location);
        continue;
      }
      return response;
    }
    return null;
  }

  static Future<File?> _download(
    int accountId,
    String name,
    String url,
    int epoch,
    void Function(double progress)? onProgress,
  ) async {
    final file = await _fileFor(accountId, name);
    final part = File('${file.path}.part');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final uri = Uri.tryParse(url);
      if (uri == null || !_validUrl(uri)) return null;
      final response = await _safeResponse(client, uri);
      if (response == null || response.statusCode != HttpStatus.ok) return null;
      final total = response.contentLength;
      if (total > _maxDownloadBytes) return null;
      var received = 0;
      final sink = part.openWrite();
      try {
        await for (final chunk in response.timeout(const Duration(seconds: 45))) {
          received += chunk.length;
          if (received > _maxDownloadBytes || (_epochs[accountId] ?? 0) != epoch) {
            throw const FileSystemException('Media download revoked or too large');
          }
          sink.add(chunk);
          if (onProgress != null && total > 0) {
            onProgress((received / total).clamp(0, 1).toDouble());
          }
        }
      } finally {
        await sink.close();
      }
      if (received == 0 || (_epochs[accountId] ?? 0) != epoch) {
        await part.delete();
        return null;
      }
      await part.rename(file.path);
      _markPresent(accountId, name, true);
      _knownSizes.remove(accountId); // Rescan: concurrent downloads may race.
      await _enforceLimit(accountId);
      return await file.exists() ? file : null;
    } catch (_) {
      try {
        if (await part.exists()) await part.delete();
      } catch (_) {}
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<int> currentSize() async {
    final accountId = _accountId;
    return _knownSizes[accountId] ??= await _scanSize(accountId);
  }

  static Future<int> _scanSize(int accountId) async {
    final dir = await _cacheDirFor(accountId);
    var size = 0;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        try {
          size += await entity.length();
        } catch (_) {}
      }
    }
    return size;
  }

  /// Clears only the currently active account's media; downloads begun before
  /// the wipe cannot repopulate the cache after it completes.
  static Future<int> clear() => clearAccount(_accountId);

  static Future<int> clearAccount(int accountId) async {
    if (accountId <= 0) throw ArgumentError.value(accountId);
    _epochs[accountId] = (_epochs[accountId] ?? 0) + 1;
    final dir = await _cacheDirFor(accountId);
    var freed = 0;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File || entity is Link) {
        try {
          if (entity is File) freed += await entity.length();
          await entity.delete();
        } catch (_) {}
      }
    }
    _knownSizes[accountId] = 0;
    for (final key in _present.where((key) => key.startsWith('$accountId:')).toList()) {
      _present.remove(key);
      _presence[key]?.value = false;
    }
    return freed;
  }

  /// Explicit account removal, no access to any other account's directory.
  static Future<void> purgeAccount(int accountId) async {
    await clearAccount(accountId);
    final dir = _directories.remove(accountId);
    if (dir != null && await dir.exists()) {
      try {
        await dir.delete();
      } catch (_) {}
    }
    _knownSizes.remove(accountId);
  }

  static Future<void> _enforceLimit(int accountId) async {
    final limit = maxBytes;
    if (limit <= 0) return;
    var total = await _scanSize(accountId);
    if (total <= limit) {
      _knownSizes[accountId] = total;
      return;
    }
    final dir = await _cacheDirFor(accountId);
    final files = <File>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File && !entity.path.endsWith('.part')) files.add(entity);
    }
    files.sort((a, b) => a.statSync().modified.compareTo(b.statSync().modified));
    for (final file in files) {
      if (total <= limit) break;
      try {
        total -= await file.length();
        await file.delete();
        _markAbsent(accountId, p.basename(file.path));
      } catch (_) {}
    }
    _knownSizes[accountId] = total;
  }

  static ValueListenable<bool> presence(String name) {
    final accountId = AccountDataScope.activeId;
    if (accountId == null) return _unscopedAbsent;
    final key = _cacheKey(accountId, name);
    return _presence.putIfAbsent(key, () {
      final notifier = ValueNotifier(_present.contains(key));
      if (!notifier.value) _existing(accountId, name).ignore();
      return notifier;
    });
  }

  static void _markPresent(int accountId, String name, bool present) {
    final key = _cacheKey(accountId, name);
    final changed = present ? _present.add(key) : _present.remove(key);
    if (changed) _presence[key]?.value = present;
  }

  static void _markAbsent(int accountId, String name) {
    final key = _cacheKey(accountId, name);
    if (_present.remove(key)) _presence[key]?.value = false;
  }

  static String _sanitize(String name) {
    final cleaned = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') return '_file';
    if (cleaned == name && cleaned.length <= 180) return cleaned;
    final digest = sha256.convert(utf8.encode(name)).toString().substring(0, 12);
    final extension = p.extension(cleaned);
    final stem = cleaned.substring(0, cleaned.length - extension.length);
    final shortened = stem.substring(0, stem.length > 155 ? 155 : stem.length);
    return '${shortened}_$digest$extension';
  }
}
