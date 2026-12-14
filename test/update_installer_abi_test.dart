import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/utils/update_checker.dart';
import 'package:libenet_nebula/core/utils/update_installer.dart';

void main() {
  test('UpdateChecker defaults to configured GitHub repository', () {
    expect(UpdateChecker.configured, isTrue);
  });

  test('AppUpdateInfo and ResolvedApkAsset hold synthetic release metadata', () {
    const info = AppUpdateInfo(
      version: '2.0.0',
      build: 200,
      tag: 'v2.0.0',
      url: 'https://github.com/Alvarezik/libenet-nebula/releases/tag/v2.0.0',
      notes: 'Synthetic release notes',
      assets: {
        'libenet-nebula-arm64-v8a-release.apk':
            'https://example.invalid/libenet-nebula-arm64-v8a-release.apk',
        'libenet-nebula-armeabi-v7a-release.apk':
            'https://example.invalid/libenet-nebula-armeabi-v7a-release.apk',
      },
      assetSizes: {
        'libenet-nebula-arm64-v8a-release.apk': 42000000,
        'libenet-nebula-armeabi-v7a-release.apk': 39000000,
      },
    );

    const resolved = ResolvedApkAsset(
      name: 'libenet-nebula-arm64-v8a-release.apk',
      url: 'https://example.invalid/libenet-nebula-arm64-v8a-release.apk',
      abi: 'arm64-v8a',
      sizeBytes: 42000000,
    );

    expect(info.assets.length, 2);
    expect(info.assetSizes['libenet-nebula-arm64-v8a-release.apk'], 42000000);
    expect(resolved.abi, 'arm64-v8a');
    expect(resolved.sizeBytes, 42000000);
  });
}
