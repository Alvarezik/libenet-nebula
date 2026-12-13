import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:libenet_nebula/core/config/app_link_preview.dart';
import 'package:libenet_nebula/core/config/app_phonebook_names.dart';
import 'package:libenet_nebula/core/privacy/nebula_privacy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Privacy-oriented defaults before preferences load', () {
    expect(NebulaPrivacy.notificationText.value, isFalse);
    expect(NebulaPrivacy.notificationSender.value, isFalse);
    expect(NebulaPrivacy.protectedScreen.value, isFalse);
    expect(NebulaPrivacy.switcherShield.value, isTrue);
    expect(NebulaPrivacy.confirmExternalLinks.value, isTrue);
    expect(AppPhonebookNames.defaultValue, isFalse);
    expect(AppLinkPreview.defaultValue, isFalse);
  });

  test('Fresh installation never enables notification content or sender', () async {
    SharedPreferences.setMockInitialValues({});
    await NebulaPrivacy.load();
    expect(NebulaPrivacy.notificationText.value, isFalse);
    expect(NebulaPrivacy.notificationSender.value, isFalse);
    expect(NebulaPrivacy.switcherShield.value, isTrue);
    expect(NebulaPrivacy.confirmExternalLinks.value, isTrue);
  });

  test('Locally requested notification preferences round-trip', () async {
    SharedPreferences.setMockInitialValues({});
    await NebulaPrivacy.setNotificationText(true);
    await NebulaPrivacy.setNotificationSender(true);
    NebulaPrivacy.notificationText.value = false;
    NebulaPrivacy.notificationSender.value = false;
    await NebulaPrivacy.load();
    expect(NebulaPrivacy.notificationText.value, isTrue);
    expect(NebulaPrivacy.notificationSender.value, isTrue);
    await NebulaPrivacy.setNotificationText(false);
    await NebulaPrivacy.setNotificationSender(false);
    await NebulaPrivacy.load();
    expect(NebulaPrivacy.notificationText.value, isFalse);
    expect(NebulaPrivacy.notificationSender.value, isFalse);
  });

  test('External links and app switcher defaults round-trip', () async {
    SharedPreferences.setMockInitialValues({});
    await NebulaPrivacy.setConfirmExternalLinks(false);
    await NebulaPrivacy.setSwitcherShield(false);
    await NebulaPrivacy.load();
    expect(NebulaPrivacy.confirmExternalLinks.value, isFalse);
    expect(NebulaPrivacy.switcherShield.value, isFalse);
    await NebulaPrivacy.setConfirmExternalLinks(true);
    await NebulaPrivacy.setSwitcherShield(true);
  });
}
