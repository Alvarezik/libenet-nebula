import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/config/app_fonts.dart';
import '../../core/config/app_shape.dart';
import '../../core/utils/link_opener.dart';
import '../../core/utils/update_checker.dart';
import '../../core/utils/update_installer.dart';
import '../../l10n/app_localizations.dart';
import 'custom_notification.dart';

Future<void> showUpdateDialog(BuildContext context, AppUpdateInfo info) async {
  String currentVersion = '';
  ResolvedApkAsset? resolvedApk;
  try {
    final pkg = await PackageInfo.fromPlatform();
    currentVersion = pkg.version;
  } catch (_) {}
  try {
    resolvedApk = await UpdateInstaller.resolveApkAsset(info);
  } catch (_) {}
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final cs = Theme.of(dialogContext).colorScheme;
      final l10n = AppLocalizations.of(dialogContext)!;
      final notes = info.notes;
      final sizeLabel = resolvedApk?.sizeBytes != null
          ? '${(resolvedApk!.sizeBytes! / (1024 * 1024)).toStringAsFixed(1)} МБ'
          : null;

      return AlertDialog(
        backgroundColor: cs.surfaceContainerHigh,
        shape: AppShape.dialogBorder,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Symbols.system_update,
                color: cs.onPrimaryContainer,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.updateAvailableTitle,
                style: TextStyle(
                  fontFamily: displayFontOf(dialogContext),
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: cs.onSurface,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetaPill(
                    label: currentVersion.isNotEmpty
                        ? 'v$currentVersion → v${info.version}'
                        : 'v${info.version}',
                    color: cs.primaryContainer,
                    textColor: cs.onPrimaryContainer,
                  ),
                  if (resolvedApk != null)
                    _MetaPill(
                      label: sizeLabel != null
                          ? '${resolvedApk.abi} · $sizeLabel'
                          : resolvedApk.abi,
                      color: cs.surfaceContainerHighest,
                      textColor: cs.onSurfaceVariant,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.updateAvailableBody(info.version),
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  l10n.updateWhatsNew,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 160),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      notes,
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    unawaited(_startUpdate(context, info));
                  },
                  icon: const Icon(Symbols.download, size: 18),
                  label: Text(l10n.updateAction),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    unawaited(openExternalUrl(context, info.url));
                  },
                  icon: const Icon(Symbols.open_in_new, size: 18),
                  label: const Text('Скачать с GitHub'),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () {
                        UpdateChecker.skip(info.tag);
                        Navigator.pop(dialogContext);
                      },
                      child: Text(
                        l10n.updateSkip,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(
                        l10n.updateLater,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    required this.color,
    required this.textColor,
  });

  final String label;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

Future<void> _startUpdate(BuildContext context, AppUpdateInfo info) async {
  if (!UpdateInstaller.isSupported) {
    await openExternalUrl(context, info.url);
    return;
  }
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateProgressDialog(info: info),
  );
}

class _UpdateProgressDialog extends StatefulWidget {
  final AppUpdateInfo info;

  const _UpdateProgressDialog({required this.info});

  @override
  State<_UpdateProgressDialog> createState() => _UpdateProgressDialogState();
}

class _UpdateProgressDialogState extends State<_UpdateProgressDialog> {
  double _progress = 0;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String _stage = 'Загрузка';
  double _speedMbps = 0;
  final Stopwatch _sw = Stopwatch();
  String? _abi;

  @override
  void initState() {
    super.initState();
    _sw.start();
    _run();
  }

  Future<void> _run() async {
    final resolved = await UpdateInstaller.resolveApkAsset(widget.info);
    if (mounted && resolved != null) {
      setState(() {
        _abi = resolved.abi;
        _totalBytes = resolved.sizeBytes ?? 0;
      });
    }

    final result = await UpdateInstaller.downloadAndInstall(
      widget.info,
      onProgress: (p) {
        if (mounted) {
          setState(() {
            _progress = p.clamp(0.0, 1.0);
            if (_progress >= 0.999) _stage = 'Установка';
          });
        }
      },
      onBytes: (received, total) {
        if (!mounted) return;
        final elapsedSec = _sw.elapsedMilliseconds / 1000.0;
        final speed = elapsedSec > 0.25 ? (received / (1024 * 1024)) / elapsedSec : 0.0;
        setState(() {
          _receivedBytes = received;
          if (total > 0) _totalBytes = total;
          _speedMbps = speed;
        });
      },
    );
    if (!mounted) return;
    Navigator.pop(context);
    if (!result.ok) {
      final l10n = AppLocalizations.of(context)!;
      final msg = result.status == UpdateInstallStatus.installFailed
          ? 'Разрешите установку из неизвестных источников для LibeNet Nebula'
          : l10n.updateDownloadFailed;
      showCustomNotification(context, msg);
      await openExternalUrl(context, widget.info.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final percent = (_progress * 100).round();
    final receivedMb = (_receivedBytes / (1024 * 1024)).toStringAsFixed(1);
    final totalMb = _totalBytes > 0
        ? (_totalBytes / (1024 * 1024)).toStringAsFixed(1)
        : null;

    return AlertDialog(
      backgroundColor: cs.surfaceContainerHigh,
      shape: AppShape.dialogBorder,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.updateDownloading,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_abi != null)
                _MetaPill(
                  label: _abi!,
                  color: cs.primaryContainer,
                  textColor: cs.onPrimaryContainer,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StageChip(label: 'Загрузка', active: _stage == 'Загрузка'),
              const SizedBox(width: 8),
              _StageChip(label: 'Установка', active: _stage == 'Установка'),
            ],
          ),
          const SizedBox(height: 16),
          RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: _progress),
              duration: const Duration(milliseconds: 180),
              builder: (context, value, _) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: value > 0 ? value : null,
                  minHeight: 6,
                  backgroundColor: cs.surfaceContainerHighest,
                  color: cs.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                totalMb != null ? '$receivedMb / $totalMb МБ' : '$receivedMb МБ',
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                  fontSize: 12,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                _speedMbps > 0.1
                    ? '${_speedMbps.toStringAsFixed(1)} МБ/с · $percent%'
                    : '$percent%',
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StageChip extends StatelessWidget {
  const _StageChip({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: active ? cs.primaryContainer : cs.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: active ? cs.primary : cs.outlineVariant,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? cs.onPrimaryContainer : cs.onSurfaceVariant,
          fontSize: 12,
          fontWeight: active ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    );
  }
}
