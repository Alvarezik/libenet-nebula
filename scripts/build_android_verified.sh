#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
command -v flutter >/dev/null || { echo "Missing Flutter SDK" >&2; exit 2; }
command -v cargo >/dev/null || { echo "Missing Rust/Cargo" >&2; exit 2; }
command -v java >/dev/null || { echo "Missing JDK 17" >&2; exit 2; }

python3 scripts/check_release_readiness.py
python3 scripts/check_integrated_release.py
python3 scripts/check_rebrand.py
python3 scripts/check_vpn_privacy.py
python3 scripts/check_sensitive_storage.py
python3 scripts/check_account_purge.py
python3 scripts/check_contacts_migration.py
bash scripts/prepare_native.sh
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
cargo test --manifest-path native/libenet_pulse/Cargo.toml
cargo check --manifest-path native/libenet_bridge/rust/Cargo.toml
flutter build apk --debug --flavor nebula

echo 'Build verified. Debug APK(s):'
find build/app/outputs/flutter-apk -maxdepth 1 -name '*.apk' -print
