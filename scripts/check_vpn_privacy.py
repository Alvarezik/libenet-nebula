#!/usr/bin/env python3
"""VPN privacy source invariants. This does NOT simulate MAX server policy."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
app = (root / 'lib/backend/api.dart').read_text()
main = (root / 'lib/main.dart').read_text()
android = (root / 'android/app/src/main/kotlin/app/libenet/nebula/MainActivity.kt').read_text()
dial = (root / 'native/libenet_pulse/src/transport/dial.rs').read_text()
cargo = (root / 'native/libenet_pulse/Cargo.toml').read_text()
assert not (root / 'lib/core/transport/vpn_bypass.dart').exists()
for token in ['TRANSPORT_VPN', 'NetworkInterface.getNetworkInterfaces', 'bindProcessToNetwork', 'getNetworkCapabilities', 'detectInterfaces', 'bindToNonVpnNetwork']:
    assert token not in android, token
for token in ['VpnBypassService', 'useBypass', 'initialVpnBypass', 'vpnBypassEnabled', 'shouldArm']:
    assert token not in app + main, token
assert 'session.connect()' in app
assert 'autoReconnect: false' in app
assert re.search(r'^default = \["transport", "calls"\]$', cargo, re.M)
assert 'external-doh = ["transport"]' in cargo
assert dial.count('external_dns_fallback(host).await') == 2
assert '#[cfg(not(feature = "external-doh"))]' in dial
print('PASS: VPN-scan and bypass removed; normal transport kept; external DNS opt-in only')
