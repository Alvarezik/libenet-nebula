import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../links/deep_link_service.dart';
import '../privacy/nebula_privacy.dart';
import '../privacy/external_link_policy.dart';

import '../../frontend/widgets/custom_notification.dart';
import '../../frontend/widgets/max_link_handler.dart';

const Set<String> _webViewSchemes = {
  'http',
  'https',
  'about',
  'data',
  'blob',
  'javascript',
  'file',
};

bool leavesWebView(String? scheme) {
  if (scheme == null || scheme.isEmpty) return false;
  return !_webViewSchemes.contains(scheme.toLowerCase());
}

const Set<String> _appSchemes = {'libenet', 'max'};

Future<void> openExternalUrl(BuildContext context, String url) async {
  final appUri = Uri.tryParse(url.trim());
  if (appUri != null && _appSchemes.contains(appUri.scheme.toLowerCase())) {
    DeepLinkService.instance.handle(appUri);
    return;
  }

  if (await tryHandleMaxLink(context, url)) return;
  if (!context.mounted) return;

  final uri = Uri.tryParse(url);
  if (uri == null) {
    showCustomNotification(context, 'Некорректная ссылка');
    return;
  }
  final decision = ExternalLinkPolicy.inspect(uri);
  if (!decision.allowed) {
    showCustomNotification(context, decision.reason);
    return;
  }
  if (!context.mounted) return;
  // Always require consent for HTTP or suspicious hosts, regardless of the
  // user's normal-link preference. This happens before the external browser
  // receives the destination (including possible tracking query parameters).
  if (NebulaPrivacy.confirmExternalLinks.value ||
      decision.risk != ExternalLinkRisk.normal) {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Открыть внешнюю ссылку?'),
        content: SelectableText(
          '${decision.host}\n\n${decision.reason}\n\n'
          'Проверьте адрес перед переходом.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Открыть'),
          ),
        ],
      ),
    );
    if (approved != true || !context.mounted) return;
  }
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showCustomNotification(context, 'Не удалось открыть ссылку');
    }
  } catch (_) {
    if (context.mounted) {
      showCustomNotification(context, 'Не удалось открыть ссылку');
    }
  }
}

Future<void> openLocationOnMap(
  BuildContext context,
  double latitude,
  double longitude, {
  double? zoom,
}) async {
  final z = (zoom ?? 15).round();
  for (final uri in _nativeMapUris(latitude, longitude, z)) {
    try {
      if (!await canLaunchUrl(uri)) continue;
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      continue;
    }
  }
  if (!context.mounted) return;
  await openExternalUrl(
    context,
    'https://yandex.ru/maps/?pt=$longitude,$latitude&z=$z&l=map',
  );
}

List<Uri> _nativeMapUris(double latitude, double longitude, int zoom) {
  if (Platform.isIOS) {
    return [
      Uri.parse(
        'yandexmaps://maps.yandex.ru/'
        '?ll=$longitude,$latitude&z=$zoom&pt=$longitude,$latitude',
      ),
      Uri.parse('maps://?ll=$latitude,$longitude&q=$latitude,$longitude'),
    ];
  }
  return [Uri.parse('geo:$latitude,$longitude?z=$zoom')];
}
