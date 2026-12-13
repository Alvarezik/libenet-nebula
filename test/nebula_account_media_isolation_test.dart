import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/storage/account_data_scope.dart';
import 'package:libenet_nebula/core/utils/download_history.dart';
import 'package:libenet_nebula/core/utils/media_cache.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TemporaryStorage extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _TemporaryStorage(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
  @override
  Future<String?> getApplicationCachePath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  final secureHistory = <String, String>{};

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('libenet-isolation');
    PathProviderPlatform.instance = _TemporaryStorage(root.path);
    SharedPreferences.setMockInitialValues({
      'recent_downloads_v1': '[{"cacheName":"legacy-private.jpg"}]',
    });
    DownloadHistory.useInMemoryPersistenceForTesting(secureHistory);
  });

  tearDownAll(() async {
    AccountDataScope.bind(null);
    DownloadHistory.onAccountChanged();
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('media files with identical names never cross account boundaries', () async {
    AccountDataScope.bind(110);
    DownloadHistory.onAccountChanged();
    final first = await MediaCache.fileFor('same-photo.jpg');
    await first.writeAsString('account 110 private content');

    AccountDataScope.bind(220);
    DownloadHistory.onAccountChanged();
    final second = await MediaCache.fileFor('same-photo.jpg');
    expect(first.path, isNot(second.path));
    expect(await MediaCache.existing('same-photo.jpg'), isNull);
    await second.writeAsString('account 220 private content');

    AccountDataScope.bind(110);
    DownloadHistory.onAccountChanged();
    expect(await (await MediaCache.existing('same-photo.jpg'))!.readAsString(),
        'account 110 private content');
    await MediaCache.purgeAccount(110);
    expect(await first.exists(), isFalse);

    AccountDataScope.bind(220);
    DownloadHistory.onAccountChanged();
    expect(await second.readAsString(), 'account 220 private content');
  });

  test('media paths cannot escape an account directory', () async {
    AccountDataScope.bind(220);
    DownloadHistory.onAccountChanged();
    final malicious = await MediaCache.fileFor('..');
    final normal = await MediaCache.fileFor('normal.pdf');
    expect(malicious.path, isNot(normal.parent.parent.path));
    expect(malicious.parent.path, normal.parent.path);
    final traversal = await MediaCache.fileFor('../../secret.txt');
    expect(traversal.parent.path, normal.parent.path);
    expect(await MediaCache.getOrDownload('unsafe', 'http://example.test/1'),
        isNull);
  });

  test('async media requests never retarget an account after switching', () async {
    AccountDataScope.bind(550);
    DownloadHistory.onAccountChanged();
    final oldFile = await MediaCache.fileFor('private-from-550.jpg');
    await oldFile.writeAsString('account 550');

    AccountDataScope.bind(660);
    DownloadHistory.onAccountChanged();
    expect(await MediaCache.existingForAccount(550, 'private-from-550.jpg'),
        isNull);
    expect(await MediaCache.getOrDownloadForAccount(
      550, 'private-from-550.jpg', 'https://example.test/asset',
    ), isNull);
    expect(await MediaCache.existing('private-from-550.jpg'), isNull);

    AccountDataScope.bind(550);
    DownloadHistory.onAccountChanged();
    expect(await (await MediaCache.existingForAccount(
      550, 'private-from-550.jpg',
    ))!.readAsString(), 'account 550');
  });

  test('private download metadata is isolated and legacy metadata discarded', () async {
    AccountDataScope.bind(330);
    DownloadHistory.onAccountChanged();
    final file = await MediaCache.fileFor('doc.txt');
    await file.writeAsString('private');
    await DownloadHistory.record(
      const DownloadMetadata(
        cacheName: 'doc.txt',
        name: 'confidential-title.txt',
        kind: DownloadKind.file,
        chatId: 123,
      ),
      file,
    );
    expect(DownloadHistory.records.value.single.name, 'confidential-title.txt');

    AccountDataScope.bind(440);
    DownloadHistory.onAccountChanged();
    await DownloadHistory.load();
    expect(DownloadHistory.records.value, isEmpty);

    AccountDataScope.bind(330);
    DownloadHistory.onAccountChanged();
    await DownloadHistory.load();
    expect(DownloadHistory.records.value.single.chatId, 123);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('recent_downloads_v1'), false);
    expect(prefs.getKeys().any((key) => key.contains('confidential-title')), false);
    await DownloadHistory.purgeAccount(330);
    DownloadHistory.onAccountChanged();
    await DownloadHistory.load();
    expect(DownloadHistory.records.value, isEmpty);
  });

  test('unknown identity never falls back to another account cache', () async {
    AccountDataScope.bind(null);
    DownloadHistory.onAccountChanged();
    expect(() => MediaCache.fileFor('secrets.txt'), throwsStateError);
  });
}
