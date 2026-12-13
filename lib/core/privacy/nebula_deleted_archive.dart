import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/libenet_settings.dart';
import '../diagnostics/nebula_diagnostics.dart';
import '../storage/app_database.dart';
import 'nebula_deleted_media_vault.dart';

/// Opt-in local preservation of messages the client actually received before
/// their deletion. Cannot reconstruct unsynced, expired or server-only content.
/// WARNING: the primary database is plaintext until SQLCipher is enabled and
/// verified on the target platform. This feature is OFF by default.
/// Presentation is deliberately independent of preservation. A user may
/// archive deletions without displaying them in the live conversation.
enum NebulaDeletedInlineStyle { glass, muted, compact }

abstract final class NebulaDeletedArchive {
  static const _inlineEnabledKey = 'nebula_archive_inline_enabled';
  static const _inlineStyleKey = 'nebula_archive_inline_style';
  static const _inlineOpacityKey = 'nebula_archive_inline_opacity';
  static const _inlineBadgeKey = 'nebula_archive_inline_badge';
  static const _inlineTimeKey = 'nebula_archive_inline_time';
  static const _textKey = 'nebula_archive_text';
  static const _mediaKey = 'nebula_archive_media_metadata';
  static const _daysKey = 'nebula_archive_retention_days';
  static const _maxKey = 'nebula_archive_max_entries';
  static const _mediaSizeKey = 'nebula_archive_media_limit_mb';

  static final ValueNotifier<bool> showInline = ValueNotifier(true);
  static final ValueNotifier<NebulaDeletedInlineStyle> inlineStyle =
      ValueNotifier(NebulaDeletedInlineStyle.glass);
  static final ValueNotifier<int> inlineOpacity = ValueNotifier(82);
  static final ValueNotifier<bool> showBadge = ValueNotifier(true);
  static final ValueNotifier<bool> showDeletedTime = ValueNotifier(true);
  static final ValueNotifier<bool> retainText = ValueNotifier(true);
  static final ValueNotifier<bool> retainMediaMetadata = ValueNotifier(true);
  static final ValueNotifier<int> retentionDays = ValueNotifier(30);
  static final ValueNotifier<int> maxEntries = ValueNotifier(2000);
  static final ValueNotifier<int> mediaLimitMB = ValueNotifier(40);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    showInline.value = prefs.getBool(_inlineEnabledKey) ?? true;
    inlineStyle.value = NebulaDeletedInlineStyle.values.firstWhere(
      (style) => style.name == prefs.getString(_inlineStyleKey),
      orElse: () => NebulaDeletedInlineStyle.glass,
    );
    inlineOpacity.value = (prefs.getInt(_inlineOpacityKey) ?? 82).clamp(45, 100).toInt();
    showBadge.value = prefs.getBool(_inlineBadgeKey) ?? true;
    showDeletedTime.value = prefs.getBool(_inlineTimeKey) ?? true;
    retainText.value = prefs.getBool(_textKey) ?? true;
    retainMediaMetadata.value = prefs.getBool(_mediaKey) ?? true;
    retentionDays.value = (prefs.getInt(_daysKey) ?? 30).clamp(1, 365).toInt();
    maxEntries.value = (prefs.getInt(_maxKey) ?? 2000).clamp(50, 20000).toInt();
    mediaLimitMB.value = (prefs.getInt(_mediaSizeKey) ?? 40).clamp(1, 250).toInt();
  }

  static Future<void> setShowInline(bool value) async {
    await (await SharedPreferences.getInstance()).setBool(_inlineEnabledKey, value);
    showInline.value = value;
  }

  static Future<void> setInlineStyle(NebulaDeletedInlineStyle value) async {
    await (await SharedPreferences.getInstance()).setString(_inlineStyleKey, value.name);
    inlineStyle.value = value;
  }

  static Future<void> setInlineOpacity(int value) async {
    final opacity = value.clamp(45, 100).toInt();
    await (await SharedPreferences.getInstance()).setInt(_inlineOpacityKey, opacity);
    inlineOpacity.value = opacity;
  }

  static Future<void> setShowBadge(bool value) async {
    await (await SharedPreferences.getInstance()).setBool(_inlineBadgeKey, value);
    showBadge.value = value;
  }

  static Future<void> setShowDeletedTime(bool value) async {
    await (await SharedPreferences.getInstance()).setBool(_inlineTimeKey, value);
    showDeletedTime.value = value;
  }

  static Future<void> setRetainText(bool v) async {
    retainText.value = v;
    (await SharedPreferences.getInstance()).setBool(_textKey, v);
  }

  static Future<void> setRetainMedia(bool v) async {
    retainMediaMetadata.value = v;
    (await SharedPreferences.getInstance()).setBool(_mediaKey, v);
  }

  static Future<void> setRetentionDays(int v) async {
    final days = v.clamp(1, 365).toInt();
    retentionDays.value = days;
    (await SharedPreferences.getInstance()).setInt(_daysKey, days);
  }

  static Future<void> setMaxEntries(int v) async {
    final count = v.clamp(50, 20000).toInt();
    maxEntries.value = count;
    (await SharedPreferences.getInstance()).setInt(_maxKey, count);
  }

  static Future<void> setMediaLimitMB(int v) async {
    final value = v.clamp(1, 250).toInt();
    mediaLimitMB.value = value;
    (await SharedPreferences.getInstance()).setInt(_mediaSizeKey, value);
  }

  static bool get enabled => LibeNetSettings.viewDeleted.value;

  // Both the chat session and foreground/background push listener can observe
  // the same delete notification. Serialize per-message preservation so a
  // second listener cannot overwrite the first archived-media list.
  static final Map<String, Future<bool>> _pending = {};
  static final Map<int, DateTime> _lastOrphanSweep = {};


  /// Invoked ONLY for an actual deletion notification or a confirmed server
  /// reconciliation. It never issues a request to recover deleted content.
  static Future<bool> onDeleted(int accountId, int chatId, String messageId) async {
    if (!enabled) {
      await AppDatabase.deleteMessage(accountId, chatId, messageId);
      return false;
    }
    final key = '$accountId/$chatId/$messageId';
    final active = _pending[key];
    if (active != null) return active;
    final work = _saveDeletion(accountId, chatId, messageId);
    _pending[key] = work;
    try {
      return await work;
    } finally {
      if (identical(_pending[key], work)) _pending.remove(key);
    }
  }

  static Future<bool> _saveDeletion(int accountId, int chatId, String messageId) async {
    final message = await AppDatabase.loadMessage(accountId, chatId, messageId);
    if (message == null) return false; // Nothing locally received to archive.
    if (message['deleted'] == 1) return true; // Already archived.

    List<String> media = [];
    if (retainMediaMetadata.value) {
      try {
        media = await NebulaDeletedMediaVault.snapshotCachedFiles(
          accountId, chatId, messageId, message['payload'],
          maxBytes: mediaLimitMB.value * 1024 * 1024);
      } catch (e) {
        // A failed attachment copy must not prevent the deletion event from
        // being applied to the message database.
        NebulaDiagnostics.instance.failure(
          NebulaLogSource.archive, 'Archived media unavailable', e);
      }
    }
    try {
      await AppDatabase.markMessageDeleted(
        accountId,
        chatId,
        messageId,
        keepText: retainText.value,
        keepMediaMetadata: retainMediaMetadata.value,
        archivedMedia: media,
      );
    } catch (_) {
      await NebulaDeletedMediaVault.remove(accountId, media);
      rethrow;
    }
    await prune(accountId);
    NebulaDiagnostics.instance.record(
      NebulaLogSource.archive,
      NebulaSeverity.info,
      'Получено событие удаления; локальная копия помечена (если была в кеше)',
    );
    return true;
  }

  static Future<void> prune(int accountId) async {
    final removedFiles = await AppDatabase.pruneDeletedArchive(
      accountId,
      olderThanMilliseconds: DateTime.now()
          .subtract(Duration(days: retentionDays.value))
          .millisecondsSinceEpoch,
      maxEntries: maxEntries.value,
    );
    // SQL was committed; media cleanup is best-effort. A filesystem failure
    // must not turn a successfully saved deletion into a false failure.
    try {
      await NebulaDeletedMediaVault.remove(accountId, removedFiles);
    } catch (e) {
      NebulaDiagnostics.instance.failure(
        NebulaLogSource.archive, 'Vault cleanup unavailable', e);
    }
    // A process can crash after deleting archive rows but before deleting
    // their media. Sweep old unreferenced files at most once per six hours.
    final now = DateTime.now();
    final previous = _lastOrphanSweep[accountId];
    if (previous != null && now.difference(previous) < const Duration(hours: 6)) {
      return;
    }
    _lastOrphanSweep[accountId] = now;
    try {
      final references = await AppDatabase.archivedMediaReferences(accountId);
      await NebulaDeletedMediaVault.sweepOrphans(accountId, references);
    } catch (e) {
      _lastOrphanSweep.remove(accountId);
      NebulaDiagnostics.instance.failure(
        NebulaLogSource.archive, 'Vault orphan sweep unavailable', e);
    }
  }
}
