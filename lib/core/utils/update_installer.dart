import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'update_checker.dart';

enum UpdateInstallStatus { done, noAsset, downloadFailed, installFailed }

class UpdateInstallResult {
  final UpdateInstallStatus status;
  final String? error;

  const UpdateInstallResult(this.status, {this.error});

  bool get ok => status == UpdateInstallStatus.done;
}

class ResolvedApkAsset {
  final String name;
  final String url;
  final String abi;
  final int? sizeBytes;

  const ResolvedApkAsset({
    required this.name,
    required this.url,
    required this.abi,
    this.sizeBytes,
  });
}

abstract class UpdateInstaller {
  static bool get isSupported => Platform.isAndroid;

  static Future<UpdateInstallResult> downloadAndInstall(
    AppUpdateInfo info, {
    void Function(double progress)? onProgress,
    void Function(int receivedBytes, int totalBytes)? onBytes,
    void Function(UpdateInstallStatus stage)? onStage,
  }) async {
    final resolved = await resolveApkAsset(info);
    if (resolved == null) {
      return const UpdateInstallResult(UpdateInstallStatus.noAsset);
    }

    onStage?.call(UpdateInstallStatus.done);
    File file;
    try {
      file = await _download(
        resolved.url,
        info.tag,
        onProgress: onProgress,
        onBytes: onBytes,
        fallbackTotal: resolved.sizeBytes ?? 0,
      );
    } catch (e) {
      return UpdateInstallResult(
        UpdateInstallStatus.downloadFailed,
        error: e.toString(),
      );
    }

    final opened = await OpenFilex.open(
      file.path,
      type: 'application/vnd.android.package-archive',
    );
    if (opened.type != ResultType.done) {
      return UpdateInstallResult(
        UpdateInstallStatus.installFailed,
        error: opened.message,
      );
    }
    return const UpdateInstallResult(UpdateInstallStatus.done);
  }

  static Future<String?> resolveApkUrl(AppUpdateInfo info) async {
    final resolved = await resolveApkAsset(info);
    return resolved?.url;
  }

  static Future<ResolvedApkAsset?> resolveApkAsset(AppUpdateInfo info) async {
    if (!Platform.isAndroid || info.assets.isEmpty) return null;

    final packageInfo = await PackageInfo.fromPlatform();
    final flavor = switch (packageInfo.packageName) {
      'ru.oneme.app' => 'oneme',
      'app.libenet.nebula' => 'nebula',
      _ => 'libenet',
    };

    final androidInfo = await DeviceInfoPlugin().androidInfo;
    final abis = androidInfo.supportedAbis;

    for (final abi in abis) {
      final exact = _findMatchingApk(
        info.assets,
        (name) => name.contains(flavor) && name.contains(abi),
      );
      if (exact != null) {
        return ResolvedApkAsset(
          name: exact.key,
          url: exact.value,
          abi: abi,
          sizeBytes: info.assetSizes[exact.key],
        );
      }
      final anyAbi = _findMatchingApk(
        info.assets,
        (name) => name.contains(abi),
      );
      if (anyAbi != null) {
        return ResolvedApkAsset(
          name: anyAbi.key,
          url: anyAbi.value,
          abi: abi,
          sizeBytes: info.assetSizes[anyAbi.key],
        );
      }
    }

    final universal = _findMatchingApk(
          info.assets,
          (name) => name.contains(flavor) && name.contains('universal'),
        ) ??
        _findMatchingApk(
          info.assets,
          (name) => name.contains('universal'),
        ) ??
        _findMatchingApk(
          info.assets,
          (name) => name.contains(flavor),
        ) ??
        _singleApk(info.assets);

    if (universal == null) return null;
    return ResolvedApkAsset(
      name: universal.key,
      url: universal.value,
      abi: abis.isNotEmpty ? abis.first : 'universal',
      sizeBytes: info.assetSizes[universal.key],
    );
  }

  static MapEntry<String, String>? _findMatchingApk(
    Map<String, String> assets,
    bool Function(String lowerName) predicate,
  ) {
    for (final entry in assets.entries) {
      final lower = entry.key.toLowerCase();
      if (lower.endsWith('.apk') && predicate(lower)) return entry;
    }
    return null;
  }

  static MapEntry<String, String>? _singleApk(Map<String, String> assets) {
    final apks = assets.entries
        .where((e) => e.key.toLowerCase().endsWith('.apk'))
        .toList();
    return apks.length == 1 ? apks.first : null;
  }

  static Future<File> _download(
    String url,
    String tag, {
    void Function(double progress)? onProgress,
    void Function(int receivedBytes, int totalBytes)? onBytes,
    int fallbackTotal = 0,
  }) async {
    final dir = await getTemporaryDirectory();
    final safeTag = tag.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${dir.path}/libenet-update-$safeTag.apk');
    final part = File('${file.path}.part');

    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'LibeNetUpdateInstaller');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw HttpException('HTTP ${response.statusCode}', uri: Uri.parse(url));
      }

      final total = response.contentLength > 0
          ? response.contentLength
          : fallbackTotal;
      var received = 0;
      final sink = part.openWrite();
      try {
        await for (final chunk in response) {
          received += chunk.length;
          sink.add(chunk);
          onBytes?.call(received, total);
          if (onProgress != null && total > 0) {
            onProgress(received / total);
          }
        }
      } finally {
        await sink.close();
      }
      if (await file.exists()) await file.delete();
      await part.rename(file.path);
      return file;
    } catch (e) {
      if (await part.exists()) {
        try {
          await part.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close();
    }
  }
}
