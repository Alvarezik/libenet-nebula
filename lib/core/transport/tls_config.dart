import 'package:libenet_bridge/libenet_bridge.dart' show setTrustMincifryCa;
import 'package:shared_preferences/shared_preferences.dart';

import '../privacy/privacy_guard.dart';

import '../config/config.dart';

abstract class TlsConfig {
  static const String prefKey = 'dev_tls_insecure';

  static Future<void> applyMincifryTrust() async {
    final prefs = await SharedPreferences.getInstance();
    setTrustMincifryCa(
      enabled:
          prefs.getBool(ServerConfig.prefTrustMincifryKey) ??
          ServerConfig.defaultTrustMincifryCa,
    );
  }

  static Future<bool> isInsecureAllowed() async {
    final prefs = await SharedPreferences.getInstance();
    return PrivacyGuard.localDiagnostics &&
        (prefs.getBool(prefKey) ?? false);
  }

  static Future<void> setInsecureAllowed(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefKey, value && PrivacyGuard.localDiagnostics);
  }
}
