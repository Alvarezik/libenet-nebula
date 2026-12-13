import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../storage/app_instance.dart';
import '../storage/account_data_scope.dart';
import 'media_cache.dart';

enum DownloadKind { photo, video, gif, audio, file }

DownloadKind downloadKindForName(
  String name, {
  DownloadKind fallback = DownloadKind.file,
}) {
  final extension = p.extension(name).toLowerCase();
  if (extension == '.gif') return DownloadKind.gif;
  if (const {
    '.mp4',
    '.mkv',
    '.mov',
    '.webm',
    '.avi',
    '.m4v',
  }.contains(extension)) {
    return DownloadKind.video;
  }
  if (const {
    '.mp3',
    '.ogg',
    '.opus',
    '.wav',
    '.m4a',
    '.flac',
  }.contains(extension)) {
    return DownloadKind.audio;
  }
  if (const {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.heic',
    '.bmp',
  }.contains(extension)) {
    return DownloadKind.photo;
  }
  return fallback;
}

class DownloadMetadata {
  final String cacheName;
  final String name;
  final DownloadKind kind;
  final String sourceName;
  final String? thumbnailUrl;
  final int expectedSize;
  final int? chatId;
  final String? messageId;
  final int? messageTime;

  const DownloadMetadata({
    required this.cacheName,
    this.name = '',
    required this.kind,
    this.sourceName = '',
    this.thumbnailUrl,
    this.expectedSize = 0,
    this.chatId,
    this.messageId,
    this.messageTime,
  });
}

class DownloadRecord {
  final String cacheName;
  final String name;
  final DownloadKind kind;
  final String sourceName;
  final String? thumbnailUrl;
  final int size;
  final int downloadedAt;
  final int? chatId;
  final String? messageId;
  final int? messageTime;

  const DownloadRecord({
    required this.cacheName,
    required this.name,
    required this.kind,
    required this.sourceName,
    required this.thumbnailUrl,
    required this.size,
    required this.downloadedAt,
    required this.chatId,
    required this.messageId,
    required this.messageTime,
  });

  factory DownloadRecord.fromJson(Map<String, dynamic> json) {
    final rawKind = json['kind']?.toString();
    final kind = DownloadKind.values.firstWhere(
      (value) => value.name == rawKind,
      orElse: () => DownloadKind.file,
    );
    return DownloadRecord(
      cacheName: json['cacheName']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      kind: kind,
      sourceName: json['sourceName']?.toString() ?? '',
      thumbnailUrl: json['thumbnailUrl']?.toString(),
      size: (json['size'] as num?)?.toInt() ?? 0,
      downloadedAt: (json['downloadedAt'] as num?)?.toInt() ?? 0,
      chatId: switch (json['chatId']) {
        final num value => value.toInt(),
        final String value => int.tryParse(value),
        _ => null,
      },
      messageId: json['messageId']?.toString(),
      messageTime: switch (json['messageTime']) {
        final num value => value.toInt(),
        final String value => int.tryParse(value),
        _ => null,
      },
    );
  }

  Map<String, dynamic> toJson() => {
    'cacheName': cacheName,
    'name': name,
    'kind': kind.name,
    'sourceName': sourceName,
    'thumbnailUrl': thumbnailUrl,
    'size': size,
    'downloadedAt': downloadedAt,
    'chatId': chatId,
    'messageId': messageId,
    'messageTime': messageTime,
  };

  DownloadRecord withSize(int value) => DownloadRecord(
    cacheName: cacheName,
    name: name,
    kind: kind,
    sourceName: sourceName,
    thumbnailUrl: thumbnailUrl,
    size: value,
    downloadedAt: downloadedAt,
    chatId: chatId,
    messageId: messageId,
    messageTime: messageTime,
  );
}

class DownloadHistory {
  static const int maxEntries = 200;
  static final ValueNotifier<List<DownloadRecord>> records = ValueNotifier(
    const [],
  );

  static Future<void>? _loading;
  static Future<void> _mutations = Future.value();
  static const FlutterSecureStorage _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
  );
  static Future<String?> Function(String)? _testRead;
  static Future<void> Function(String, String)? _testWrite;
  static Future<void> Function(String)? _testDelete;

  /// A secure storage failure must never downgrade recent chat metadata to
  /// SharedPreferences. The in-memory list stays usable for this process.
  static final ValueNotifier<bool> persistentStorageAvailable = ValueNotifier(true);

  @visibleForTesting
  static void useInMemoryPersistenceForTesting(Map<String, String> store) {
    _testRead = (key) async => store[key];
    _testWrite = (key, value) async { store[key] = value; };
    _testDelete = (key) async { store.remove(key); };
  }

  static Future<String?> _secureRead(String key) async =>
      _testRead != null ? _testRead!(key) : _secure.read(key: key);

  static Future<void> _secureDelete(String key) async {
    if (_testDelete != null) return _testDelete!(key);
    await _secure.delete(key: key);
  }

  static Future<void> purgeAccount(int accountId) async {
    if (accountId <= 0) return;
    await _secureDelete(_keyFor(accountId));
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyKey);
    if (AccountDataScope.activeId == accountId) onAccountChanged();
  }

  static Future<void> _secureWrite(String key, String value) async {
    if (_testWrite != null) return _testWrite!(key, value);
    await _secure.write(key: key, value: value);
  }


  static String _keyFor(int id) => 'recent_downloads_v2${AppInstance.suffix}_$id';
  static String get _legacyKey => 'recent_downloads_v1${AppInstance.suffix}';

  static Future<void> purgeLegacyMetadata() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_legacyKey)) await prefs.remove(_legacyKey);
  }


  /// Called whenever the selected account changes. Never show another user's
  /// previously loaded history while the next account is loading.
  static void onAccountChanged() {
    _loading = null;
    records.value = const [];
  }

  @visibleForTesting
  static void resetForTesting() {
    _loading = null;
    _mutations = Future.value();
    records.value = const [];
  }

  static Future<void> load() => _loading ??= _load();

  static Future<void> refresh() => _enqueue(() async {
    final revision = AccountDataScope.revision;
    await load();
    if (revision != AccountDataScope.revision) return;
    final available = await _available(records.value);
    if (revision != AccountDataScope.revision) return;
    if (listEquals(available, records.value)) return;
    records.value = List.unmodifiable(available);
    await _save();
  });

  static Future<void> record(DownloadMetadata metadata, File file) =>
      _enqueue(() async {
        final revision = AccountDataScope.revision;
        await load();
        if (revision != AccountDataScope.revision) return;
        if (!await file.exists()) return;
        final accountId = AccountDataScope.activeId;
        if (accountId == null ||
            !await MediaCache.belongsToAccount(accountId, file)) return;
        if (revision != AccountDataScope.revision) return;
        final actualSize = await file.length();
        final entry = DownloadRecord(
          cacheName: metadata.cacheName,
          name: metadata.name,
          kind: metadata.kind,
          sourceName: metadata.sourceName,
          thumbnailUrl: metadata.thumbnailUrl,
          size: actualSize > 0 ? actualSize : metadata.expectedSize,
          downloadedAt: DateTime.now().millisecondsSinceEpoch,
          chatId: metadata.chatId,
          messageId: metadata.messageId,
          messageTime: metadata.messageTime,
        );
        final next = <DownloadRecord>[
          entry,
          ...records.value.where((item) => item.cacheName != entry.cacheName),
        ];
        if (next.length > maxEntries) next.removeRange(maxEntries, next.length);
        records.value = List.unmodifiable(next);
        await _save();
      });

  static Future<void> remove(String cacheName) => _enqueue(() async {
    final revision = AccountDataScope.revision;
    await load();
    if (revision != AccountDataScope.revision) return;
    final next = records.value
        .where((item) => item.cacheName != cacheName)
        .toList(growable: false);
    if (next.length == records.value.length) return;
    records.value = List.unmodifiable(next);
    await _save();
  });

  static Future<void> clear() => _enqueue(() async {
    final revision = AccountDataScope.revision;
    await load();
    if (revision != AccountDataScope.revision) return;
    records.value = const [];
    await _save();
  });

  static Future<File?> fileFor(
    DownloadRecord record, {
    bool touch = true,
  }) async {
    if (touch) return MediaCache.existing(record.cacheName);
    final file = await MediaCache.fileFor(record.cacheName);
    return await file.exists() && await file.length() > 0 ? file : null;
  }

  static Future<void> _load() async {
    final accountId = AccountDataScope.activeId;
    final revision = AccountDataScope.revision;
    if (accountId == null) {
      records.value = const [];
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    String? raw;
    try {
      raw = await _secureRead(_keyFor(accountId));
      persistentStorageAvailable.value = true;
    } catch (_) {
      persistentStorageAvailable.value = false;
    }
    // Legacy downloads mixed multiple accounts and disclosed chat titles.
    // Never attribute the unscoped metadata to the currently selected account.
    if (prefs.containsKey(_legacyKey)) await prefs.remove(_legacyKey);
    if (revision != AccountDataScope.revision) return;
    var loaded = raw == null ? <DownloadRecord>[] : _decode(raw);
    loaded = await _available(loaded);
    if (revision != AccountDataScope.revision) return;
    loaded.sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    if (loaded.length > maxEntries) loaded = loaded.sublist(0, maxEntries);
    records.value = List.unmodifiable(loaded);
    await _save();
  }

  static List<DownloadRecord> _decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map(
            (item) => DownloadRecord.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((item) => item.cacheName.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<DownloadRecord>> _available(
    List<DownloadRecord> source,
  ) async {
    final available = <DownloadRecord>[];
    for (final record in source) {
      final file = await fileFor(record, touch: false);
      if (file == null) continue;
      final size = await file.length();
      available.add(size == record.size ? record : record.withSize(size));
    }
    return available;
  }

  static Future<void> _save() async {
    final accountId = AccountDataScope.activeId;
    if (accountId == null) return;
    final revision = AccountDataScope.revision;
    final contents = jsonEncode(records.value.map((item) => item.toJson()).toList());
    final prefs = await SharedPreferences.getInstance();
    if (revision != AccountDataScope.revision) return;
    try {
      await _secureWrite(_keyFor(accountId), contents);
      persistentStorageAvailable.value = true;
    } catch (_) {
      // Do not write sensitive chat names/message IDs to a plaintext fallback.
      persistentStorageAvailable.value = false;
    }
  }

  static Future<void> _enqueue(Future<void> Function() operation) {
    final revision = AccountDataScope.revision;
    final accountId = AccountDataScope.activeId;
    final next = _mutations.then((_) async {
      if (accountId == null || revision != AccountDataScope.revision) return;
      await operation();
    });
    _mutations = next.catchError((_) {});
    return next;
  }
}
