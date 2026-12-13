#!/usr/bin/env python3
"""Static privacy invariants. Never claim this proves absence of server tracking."""
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
errors = []

def check(label, condition):
    print(("PASS" if condition else "FAIL") + ": " + label)
    if not condition: errors.append(label)

def read(path):
    return (ROOT / path).read_text(encoding="utf-8")

manifest = ET.parse(ROOT / "android/app/src/main/AndroidManifest.xml").getroot()
ANDROID = "{http://schemas.android.com/apk/res/android}"
app = manifest.find("application")
check("Android backup blocked", app is not None and app.get(ANDROID + "allowBackup") == "false")
check("Android cleartext blocked", app is not None and app.get(ANDROID + "usesCleartextTraffic") == "false")
services = app.findall("service") if app is not None else []
nfc = [s for s in services if s.get(ANDROID + "name") == ".NfcHostApduService"]
check("unapproved NFC Digital ID disabled", len(nfc) == 1 and nfc[0].get(ANDROID + "enabled") == "false")
privacy = read("lib/core/privacy/privacy_guard.dart")
check("diagnostics compile-gated to debug", "kDebugMode && bool.fromEnvironment('LIBENET_LOCAL_DIAGNOSTICS'" in privacy)
bridge = read("native/libenet_bridge/lib/libenet_bridge.dart")
check("wire tap defaults off at source", "bool wireLogEnabled = false" in bridge and "wireLog: sink" in bridge)
api = read("lib/backend/api.dart")
check("API respects wire tap gate", "wireLogEnabled: PrivacyGuard.enableWireLogging" in api)
check("native ID impersonation removed", "ru.oneme.app" not in read("lib/backend/modules/digital_id.dart"))
check("no HTTP IP profiling", "ip-api.com" not in read("lib/frontend/screens/profile/devices_screen.dart"))
web = read("lib/frontend/screens/webapp/web_app_screen.dart")
check("mini-app third party cookies disabled", "thirdPartyCookiesEnabled: false" in web)
check("mini-app cross-origin host blocked", "AuthLinkPolicy.isSameWebOrigin(uri, trustedOrigin)" in web)
check("TLS insecure disabled in normal builds", "PrivacyGuard.localDiagnostics" in read("lib/core/transport/tls_config.dart"))
check("no default FCM initialization", "defaultValue: false" in read("lib/main.dart") and "LIBENET_ENABLE_FCM" in read("lib/main.dart"))
check("status polling default off", "selfOnlineCheck = ValueNotifier(false)" in read("lib/core/config/libenet_settings.dart"))
check("new links don't start previews by default", "static const bool defaultValue = false" in read("lib/core/config/app_link_preview.dart"))

# New checks: protect both the Dart FKM and native FCM pathways.
nebula = read("lib/core/privacy/nebula_privacy.dart")
phonebook = read("lib/core/config/app_phonebook_names.dart")
notifications = read("lib/core/push/fkm_controller.dart")
native_priv = read("android/app/src/main/kotlin/app/libenet/nebula/NebulaNotificationPrivacy.kt")
native_push = read("android/app/src/main/kotlin/app/libenet/nebula/LibeNetFcmService.kt")
native_call = read("android/app/src/main/kotlin/app/libenet/nebula/CallNotifier.kt")
main = read("lib/main.dart")
check("phonebook contact access opt-in", "static const bool defaultValue = false;" in phonebook)
check("notification text and sender hidden before initialization", "notificationText = ValueNotifier(false)" in nebula and "notificationSender = ValueNotifier(false)" in nebula)
check("privacy loaded before FKM notification listener", main.index("await NebulaPrivacy.load()") < main.index("FkmController.instance.init(api)"))
check("Dart FKM local redaction applied", "config.pushDetails && NebulaPrivacy.notificationText.value" in notifications and "NebulaPrivacy.notificationSender.value" in notifications)
check("native FCM fail-closed defaults", "getBoolean(SHOW_TEXT, false)" in native_priv and "getBoolean(SHOW_SENDER, false)" in native_priv)
check("native FCM message and edit redaction", "NebulaNotificationPrivacy.allowText(ctx)" in native_push and "NebulaNotificationPrivacy.allowSender(ctx)" in native_push)
check("native call identity redacted", "NebulaNotificationPrivacy.allowSender(ctx)" in native_call)
check("sensitive content purged on privacy reduction", "if (wasMorePermissive) LibeNetNotifier(ctx).clearAllMessages()" in native_priv and 'pushPrefs().edit().clear().apply()' in native_push)
check("Android screenshot protection bridge exists", '"setSecureScreen"' in read("android/app/src/main/kotlin/app/libenet/nebula/MainActivity.kt") and "FLAG_SECURE" in read("android/app/src/main/kotlin/app/libenet/nebula/MainActivity.kt"))
# Nothing in the app may query VPN state or route around the user's VPN.
android_activity = read("android/app/src/main/kotlin/app/libenet/nebula/MainActivity.kt")
check("VPN bypass service removed", not (ROOT / "lib/core/transport/vpn_bypass.dart").exists())
check("no Android VPN scan or process routing", all(x not in android_activity for x in (
    "TRANSPORT_VPN", "NetworkInterface.getNetworkInterfaces", "bindProcessToNetwork",
    "detectInterfaces", "vpn_bypass", "getNetworkCapabilities", "allNetworks")))
check("no Dart VPN scanning or routing", all(x not in api + main for x in (
    "VpnBypassService", "shouldArm", "initialVpnBypass", "vpnBypassEnabled")))
check("no VPN bypass debug control", "vpnBypassEnabled" not in read("lib/frontend/debug/network_section.dart"))
dial = read("native/libenet_pulse/src/transport/dial.rs")
pulse_cargo = read("native/libenet_pulse/Cargo.toml")
check("third-party DNS fallback compile-gated", '#[cfg(feature = "external-doh")]' in dial
    and "external_dns_fallback(host).await" in dial and 'external-doh = ["transport"]' in pulse_cargo
    and 'default = ["transport", "calls"]' in pulse_cargo)
check("local notification and privacy UI controls exist", "Центр приватности" in read("lib/frontend/screens/profile/libenet_settings_screen.dart") and "Включить строгую приватность" in read("lib/frontend/screens/profile/libenet_settings_screen.dart"))
check("raw incoming sharing URI never logged", '"cannot read $uri:' not in read("android/app/src/main/kotlin/app/libenet/nebula/ShareIntake.kt"))

if errors:
    sys.exit(1)
print("All static privacy invariants hold. Runtime traffic audit is still required.")
