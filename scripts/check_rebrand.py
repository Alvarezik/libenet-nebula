#!/usr/bin/env python3
"""Verify LibeNet Nebula source/package/native identities without a Flutter SDK."""
from pathlib import Path
import re
import sys
import json
import tomllib
import plistlib
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
errors = []


def require(condition, message):
    if not condition:
        errors.append(message)


def read(path):
    p = root / path
    require(p.exists(), f'missing {path}')
    return p.read_text(encoding='utf-8') if p.exists() else ''


app_pubspec = read('pubspec.yaml')
bridge_pubspec = read('native/libenet_bridge/pubspec.yaml')
crypto_pubspec = read('native/libenet_crypto/pubspec.yaml')
require(bool(re.search(r'^name: libenet_nebula$', app_pubspec, re.M)), 'Flutter package name')
require(bool(re.search(r'^name: libenet_bridge$', bridge_pubspec, re.M)), 'Bridge package name')
require(bool(re.search(r'^name: libenet_crypto$', crypto_pubspec, re.M)), 'Crypto package name')
require(bool(re.search(r'^  libenet_bridge:\n    path: native/libenet_bridge$', app_pubspec, re.M)), 'Local bridge dependency')
require(bool(re.search(r'^  libenet_crypto:\n    path: native/libenet_crypto$', app_pubspec, re.M)), 'Local crypto dependency')
lock = read('pubspec.lock')
require(bool(re.search(r'^  libenet_bridge:\n(?:(?!^  \S).)*?path: "native/libenet_bridge"', lock, re.M | re.S)), 'Lockfile bridge path')
require('path: "native/libenet"' not in lock, 'Lockfile obsolete path')

with (root / 'native/libenet_bridge/rust/Cargo.toml').open('rb') as f:
    bridge = tomllib.load(f)
with (root / 'native/libenet_pulse/Cargo.toml').open('rb') as f:
    core = tomllib.load(f)
require(bridge['package']['name'] == 'libenet_bridge', 'Rust FFI crate name')
require(bridge['dependencies']['libenet_pulse']['path'] == '../../libenet_pulse', 'Rust core path dependency')
require(core['package']['name'] == 'libenet_pulse', 'Rust protocol crate name')
require(core['lib']['name'] == 'libenet_pulse', 'Rust protocol library name')

for pkg in ('libenet_bridge', 'libenet_crypto'):
    d = read(f'native/{pkg}/lib/src/rust/frb_generated.dart')
    r = read(f'native/{pkg}/rust/src/frb_generated.rs')
    dh = re.search(r'rustContentHash => (-?\d+);', d)
    rh = re.search(r'FLUTTER_RUST_BRIDGE_CODEGEN_CONTENT_HASH: i32 = (-?\d+);', r)
    require(bool(dh and rh and dh.group(1) == rh.group(1)), f'{pkg} FFI content hash mismatch')
    require(f"stem: '{pkg}'" in d, f'{pkg} shared library stem')

manifest = read('android/app/src/main/AndroidManifest.xml')
ET.fromstring(manifest)
require('app.libenet.nebula.MainActivity' in manifest, 'Android launcher activity reference')
require((root / 'android/app/src/main/kotlin/app/libenet/nebula/MainActivity.kt').is_file(), 'Android launcher source path')
for path in (root / 'android/app/src/main/kotlin/app/libenet/nebula').rglob('*.kt'):
    require('package app.libenet.nebula' in path.read_text(), f'Kotlin package {path.name}')
android_gradle = read('android/app/build.gradle.kts')
require('namespace = "app.libenet.nebula"' in android_gradle, 'Android namespace')
require('applicationId = "app.libenet.nebula"' in android_gradle, 'Android applicationId')
require('create("nebula")' in android_gradle, 'Android nebula flavor')
require((root / 'android/app/src/nebula/AndroidManifest.xml').exists(), 'Android flavor source set')
for gs_path in root.glob('android/**/google-services.json'):
    gs_text = gs_path.read_text(encoding='utf-8')
    require('app.libenet.nebula' in gs_text, f'{gs_path.name} belongs to app.libenet.nebula')
    require('ru.oneme.app' not in gs_text, f'{gs_path.name} has no inherited upstream ID')

for path in ('ios/Runner/Info.plist', 'macos/Runner/Info.plist'):
    with (root / path).open('rb') as f:
        p = plistlib.load(f)
    require(p.get('CFBundleDisplayName') == 'LibeNet Nebula', f'{path} display name')
for path in ('ios/Runner.xcodeproj/project.pbxproj', 'macos/Runner.xcodeproj/project.pbxproj'):
    require('app.libenet.nebula' in read(path), f'{path} bundle ID')

for path in ('native/libenet_bridge/ios/libenet_bridge.podspec', 'native/libenet_bridge/macos/libenet_bridge.podspec'):
    require("s.name             = 'libenet_bridge'" in read(path), f'{path} pod name')
    require('libenet_bridge' in read(path), f'{path} native library')
for path in ('native/libenet_bridge/linux/CMakeLists.txt', 'native/libenet_bridge/windows/CMakeLists.txt'):
    require('libenet_bridge_bundled_libraries' in read(path), f'{path} exported library')

for path in ('lib/l10n/app_en.arb', 'lib/l10n/app_ru.arb'):
    j = json.loads(read(path))
    require('LibeNet Nebula' in j['loginTitle'], f'{path} login branding')
require((root/'assets/libenet.png').exists(), 'Temporary project brand art')
require('PRODUCT_NAME = LibeNetNebula\n' in read('macos/Runner/Configs/AppInfo.xcconfig'), 'macOS product name')
require('Exec=LibeNetNebula\n' in read('packaging/linux/app.libenet.nebula.desktop'), 'Linux desktop entry executable')
require('LibeNetNebula' in read('windows/CMakeLists.txt'), 'Windows executable name')

# Check all local package imports; this catches stale renames without relying on Flutter.
packages = {
    'libenet_nebula': root/'lib',
    'libenet_bridge': root/'native/libenet_bridge/lib',
    'libenet_crypto': root/'native/libenet_crypto/lib',
}
for area in ('lib', 'test', 'native/libenet_bridge', 'native/libenet_crypto'):
    for path in (root/area).rglob('*.dart'):
        contents = path.read_text(encoding='utf-8')
        for name, rel in re.findall(r"package:(libenet_nebula|libenet_bridge|libenet_crypto)/([^'\"]+)", contents):
            require((packages[name]/rel).is_file(), f'Unresolved Dart import: {path.relative_to(root)} package:{name}/{rel}')
        require('package:libenet/' not in contents, f'Old Dart bridge import: {path.relative_to(root)}')

# Search relevant non-binary sources for abandoned identifiers.
old_terms = ('libenet-net', 'libenet_net', 'libenet_dart', 'libenet_app', 'app.libenet.client', 'native/libenet/', 'package:libenet/')
for path in root.rglob('*'):
    if path == Path(__file__).resolve():
        continue
    if not path.is_file() or path.stat().st_size > 3_000_000 or path.suffix not in {'.dart','.rs','.toml','.kts','.kt','.swift','.pbxproj','.podspec','.xml','.yaml','.yml','.md','.py','.cmake','.gradle','.lock'}:
        continue
    try: contents = path.read_text(encoding='utf-8')
    except UnicodeError: continue
    for old in old_terms:
        require(old not in contents, f'Old identifier `{old}` in {path.relative_to(root)}')

if errors:
    print('\n'.join('FAIL: ' + x for x in errors))
    sys.exit(1)
print('PASS: LibeNet Nebula identity, local Rust bindings, platform IDs, and imports')
