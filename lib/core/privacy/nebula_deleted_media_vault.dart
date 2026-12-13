import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';

import '../utils/media_cache.dart';

/// Copies only *already cached* file attachments of deleted messages.
/// Never downloads content after deletion. Stored under Application Support
/// in an account-scoped folder, not in a public gallery. It inherits the
/// operating system's at-rest protections but is NOT independently encrypted.
abstract final class NebulaDeletedMediaVault {
  static const int maxPerFile = 40 * 1024 * 1024;

  // These names mirror the cache conventions in photo_viewer.dart,
  // voice_bubble.dart, file_bubble.dart, and video_note_bubble.dart.
  // This is intentionally not a network URL resolver.
  static String? _cacheNameFor(Map raw, String messageId) {
    final type = raw['_type']?.toString().toUpperCase();
    switch (type) {
      case 'FILE':
        final id = raw['fileId'];
        final name = raw['name'];
        if (id is! int || name is! String || name.isEmpty || name.length > 180) return null;
        return '${id}_$name';
      case 'PHOTO':
        final id = raw['photoId'];
        return id is int && id > 0 ? 'photo_$id.jpg' : null;
      case 'VIDEO':
        final id = raw['videoId'];
        if (raw['videoType'] == 1) return 'videonote_$id.mp4';
        return 'video_${id ?? messageId}.mp4';
      case 'AUDIO':
        return '${raw['audioId'] ?? messageId}.ogg';
      default:
        return null;
    }
  }

  static Future<Directory> _directory(int accountId) async {
    if (accountId <= 0) throw ArgumentError.value(accountId);
    final base = await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'nebula_deleted_vault', 'account_$accountId'));
    await dir.create(recursive: true);
    if (Platform.isIOS) {
      // Fail closed: a private archive must not silently become an iCloud
      // backup source when native exclusion could not be applied.
      final excluded = await const MethodChannel('app.libenet.nebula/privacy')
          .invokeMethod<bool>('excludeVaultFromBackup', dir.path);
      if (excluded != true) {
        throw StateError('Backup exclusion unavailable for private archive');
      }
    }
    return dir;
  }

  /// Returns relative, hash-only filenames. Never records a URL, token,
  /// original file name, absolute path or a media ID in the archive index.
  static Future<List<String>> snapshotCachedFiles(
    int accountId,
    int chatId,
    String messageId,
    Object? rawPayload, {
    int maxBytes = maxPerFile,
  }) async {
    if (rawPayload is! String || rawPayload.isEmpty) return const [];
    Map<String, dynamic> payload;
    try {
      payload = Map<String, dynamic>.from(jsonDecode(rawPayload) as Map);
    } catch (_) {
      return const [];
    }
    final attaches = payload['attaches'];
    if (attaches is! List) return const [];
    final result = <String>[];
    final dir = await _directory(accountId);
    for (final raw in attaches.take(16)) {
      if (raw is! Map) continue;
      final cacheName = _cacheNameFor(raw, messageId);
      if (cacheName == null) continue;
      // Path resolution through MediaCache enforces account isolation.
      final cached = await MediaCache.existingForAccount(accountId, cacheName);
      if (cached == null) continue;
      final size = await cached.length();
      if (size <= 0 || size > maxBytes.clamp(1, 250 * 1024 * 1024)) continue;
      final digest = sha256.convert(utf8.encode('$accountId/$chatId/$messageId/$cacheName'));
      final originalExt = p.extension(cacheName).toLowerCase();
      const allowed = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.mp4',
        '.mov', '.mkv', '.webm', '.mp3', '.ogg', '.opus', '.pdf'};
      final ext = allowed.contains(originalExt) ? originalExt : '.bin';
      final basename = '$digest$ext';
      final dst = File(p.join(dir.path, basename));
      // Never copy directly into a visible archive filename. An interrupted
      // copy could otherwise produce a seemingly valid but truncated file.
      final nonce = Random.secure().nextInt(1 << 32).toRadixString(16);
      final stage = File(p.join(dir.path, '$basename.$nonce.part'));
      try {
        // Previously completed files may be reused, but a truncated old
        // file is not treated as a complete saved attachment.
        if (await dst.exists() && await dst.length() == size) {
          result.add(basename);
          continue;
        }
        await cached.copy(stage.path);
        if (await stage.length() != size) continue;
        // Avoid destroying an existing valid archive when two listeners
        // process one deletion at nearly the same time.
        if (await dst.exists() && await dst.length() == size) {
          result.add(basename);
          continue;
        }
        // A previous direct-copy implementation could leave truncated
        // destinations. Remove only after the complete stage exists.
        if (await dst.exists()) await dst.delete();
        await stage.rename(dst.path);
        result.add(basename);
      } catch (_) {
        // Failure to snapshot media is not a reason to fail chat deletion.
      } finally {
        try { if (await stage.exists()) await stage.delete(); } catch (_) {}
      }
    }
    return result;
  }

  static Future<File?> resolve(int accountId, String name) async {
    if (!RegExp(r'^[a-f0-9]{64}\.(?:jpg|jpeg|png|webp|gif|mp4|mov|mkv|webm|mp3|ogg|opus|pdf|bin)$').hasMatch(name)) return null;
    final dir = await _directory(accountId);
    final file = File(p.join(dir.path, name));
    return await file.exists() ? file : null;
  }

  static Future<void> remove(int accountId, Iterable<String> names) async {
    for (final name in names) {
      final file = await resolve(accountId, name);
      if (file == null) continue;
      try { await file.delete(); } catch (_) {}
    }
  }

  /// Recover disk space after a crash between SQL pruning and file cleanup.
  /// Only hash-named vault files and stale .part stages are eligible. A grace
  /// period protects files currently being copied by another event handler.
  /// No network request is made. Unknown files are left untouched.
  static Future<int> sweepOrphans(
    int accountId,
    Set<String> referenced, {
    Duration grace = const Duration(hours: 24),
  }) async {
    if (accountId <= 0) return 0;
    final root = await getApplicationSupportDirectory();
    final dir = Directory(p.join(root.path, 'nebula_deleted_vault', 'account_$accountId'));
    if (!await dir.exists()) return 0;
    final cutoff = DateTime.now().subtract(grace);
    final hashed = RegExp(r'^[a-f0-9]{64}\.(?:jpg|jpeg|png|webp|gif|mp4|mov|mkv|webm|mp3|ogg|opus|pdf|bin)$');
    final staged = RegExp(r'^[a-f0-9]{64}\.(?:jpg|jpeg|png|webp|gif|mp4|mov|mkv|webm|mp3|ogg|opus|pdf|bin)\.[a-f0-9]+\.part$');
    var removed = 0;
    await for (final entry in dir.list(followLinks: false)) {
      if (entry is! File) continue;
      final name = p.basename(entry.path);
      if (!(hashed.hasMatch(name) || staged.hasMatch(name))) continue;
      if (referenced.contains(name)) continue;
      try {
        if ((await entry.lastModified()).isBefore(cutoff)) {
          await entry.delete();
          removed++;
        }
      } catch (_) {
        // Files may vanish while a foreground cleanup is running.
      }
    }
    return removed;
  }

  static Future<void> purgeAccount(int accountId) async {
    if (accountId <= 0) return;
    final root = await getApplicationSupportDirectory();
    final dir = Directory(p.join(root.path, 'nebula_deleted_vault', 'account_$accountId'));
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
