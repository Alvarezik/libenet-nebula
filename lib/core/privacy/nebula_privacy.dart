import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// On-device, per-installation privacy controls. These do not change the
/// server's view of the user, account, or required transport connections.
///
/// Default values are deliberately safe even before [load] completes.
abstract final class NebulaPrivacy {
  static const notificationTextKey = 'nebula_privacy_notification_text';
  static const notificationSenderKey = 'nebula_privacy_notification_sender';
  static const protectedScreenKey = 'nebula_privacy_secure_screen';
  static const switcherShieldKey = 'nebula_privacy_switcher_shield';
  static const confirmExternalLinksKey = 'nebula_privacy_confirm_external_links';
  static const relayOnlyCallsKey = 'nebula_privacy_relay_only_calls';

  /// Never disclose message text in on-device FKM notifications by default.
  static final ValueNotifier<bool> notificationText = ValueNotifier(false);

  /// Never disclose sender and chat titles in on-device FKM notifications.
  static final ValueNotifier<bool> notificationSender = ValueNotifier(false);

  /// Android FLAG_SECURE: opt-in to keep user screenshots functional.
  static final ValueNotifier<bool> protectedScreen = ValueNotifier(false);

  /// Cross-platform Flutter app switcher mask; enabled by default.
  static final ValueNotifier<bool> switcherShield = ValueNotifier(true);

  /// Ask before handing chat links to the system browser.
  static final ValueNotifier<bool> confirmExternalLinks = ValueNotifier(true);

  /// Only permit TURN relay candidates in peer-to-peer calls when enabled.
  /// Calls may fail if the server doesn't provide usable TURN credentials.
  static final ValueNotifier<bool> relayOnlyCalls = ValueNotifier(false);

  static const MethodChannel _privacyChannel =
      MethodChannel('app.libenet.nebula/privacy');

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    notificationText.value = prefs.getBool(notificationTextKey) ?? false;
    notificationSender.value = prefs.getBool(notificationSenderKey) ?? false;
    protectedScreen.value = prefs.getBool(protectedScreenKey) ?? false;
    switcherShield.value = prefs.getBool(switcherShieldKey) ?? true;
    confirmExternalLinks.value = prefs.getBool(confirmExternalLinksKey) ?? true;
    relayOnlyCalls.value = prefs.getBool(relayOnlyCallsKey) ?? false;
    await _syncProtectedScreen();
    await _syncNativeNotifications();
    await _syncNativeSwitcherShield();
  }

  static Future<void> setNotificationText(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(notificationTextKey, enabled);
    notificationText.value = enabled;
    await _syncNativeNotifications();
  }

  static Future<void> setNotificationSender(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(notificationSenderKey, enabled);
    notificationSender.value = enabled;
    await _syncNativeNotifications();
  }

  static Future<void> setSwitcherShield(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(switcherShieldKey, enabled);
    switcherShield.value = enabled;
    await _syncNativeSwitcherShield();
  }

  static Future<void> setConfirmExternalLinks(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(confirmExternalLinksKey, enabled);
    confirmExternalLinks.value = enabled;
  }

  static Future<void> setRelayOnlyCalls(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(relayOnlyCallsKey, enabled);
    relayOnlyCalls.value = enabled;
  }

  static Future<bool> setProtectedScreen(bool enabled) async {
    if (!Platform.isAndroid) return false;
    try {
      await _privacyChannel.invokeMethod<void>('setSecureScreen', enabled);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(protectedScreenKey, enabled);
      protectedScreen.value = enabled;
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> _syncNativeSwitcherShield() async {
    if (!Platform.isIOS) return;
    try {
      await _privacyChannel.invokeMethod<void>(
        'setSwitcherShield', switcherShield.value,
      );
    } on PlatformException {
      // The native snapshot protection could not be synchronized.
    } on MissingPluginException {
      // Nonstandard embeddings and widget tests may lack the bridge.
    }
  }

  static Future<void> _syncNativeNotifications() async {
    if (!Platform.isAndroid) return;
    try {
      await _privacyChannel.invokeMethod<void>('setNotificationPrivacy', {
        'showText': notificationText.value,
        'showSender': notificationSender.value,
      });
    } on PlatformException {
      // Native notifications remain hidden on channel failure (safe default).
    } on MissingPluginException {
      // Native defaults still hide content and sender.
    }
  }

  static Future<void> _syncProtectedScreen() async {
    if (!Platform.isAndroid) return;
    try {
      await _privacyChannel.invokeMethod<void>(
        'setSecureScreen',
        protectedScreen.value,
      );
    } on PlatformException {
      // No false guarantee: UI won't claim availability of this feature.
    } on MissingPluginException {
      // Widget/unit tests and nonstandard embedding may lack the bridge.
    }
  }
}
