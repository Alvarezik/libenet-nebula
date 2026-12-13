import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../backend/modules/webapp.dart' show WebAppLaunch;
import '../../../core/privacy/auth_link_policy.dart';
import '../../../main.dart' show digitalIdModule, webAppModule;
import '../webapp/web_app_screen.dart';

Future<void> resetDigitalIdWebData() async {
  // Never clear cookies for unrelated mini-apps or websites.
  await CookieManager.instance().deleteCookies(
    url: WebUri('https://digital-id.max.ru/'),
  );
}

Future<void> resetDigitalIdSession() async {
  digitalIdModule.reset();
  try {
    await resetDigitalIdWebData();
  } catch (_) {}
}

class DigitalIdWebScreen extends StatelessWidget {
  final WebAppLaunch? initialLaunch;

  const DigitalIdWebScreen({super.key, this.initialLaunch});

  @override
  Widget build(BuildContext context) {
    return WebAppScreen(
      title: 'Цифровой ID',
      preferSystemUserAgent: true,
      privateChannel: true,
      loader: () async => initialLaunch ?? await webAppModule.fetchDigitalId(),
      onExternalCallback: webAppModule.handleExternalCallback,
      shouldOverrideUrlLoading: (_, action, _) async {
        final uri = action.request.url;
        if (AuthLinkPolicy.isMaxService(uri)) {
          return NavigationActionPolicy.ALLOW;
        }
        if (AuthLinkPolicy.isGosuslugi(uri)) {
          await launchUrl(
            Uri.parse(uri!.toString()),
            mode: LaunchMode.externalApplication,
          );
        }
        // Includes http, JavaScript, untrusted hosts and intent URLs.
        return NavigationActionPolicy.CANCEL;
      },
    );
  }
}
