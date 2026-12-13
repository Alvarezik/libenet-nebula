# LibeNet Nebula

**LibeNet Nebula** (`v0.2.3+8`) is a cross-platform Flutter client for the MAX messaging protocol, featuring an in-process Rust network engine (**`libenet_pulse`**), local message encryption (**`libenet_crypto`**), a neutral-dark / cyan-ice visual identity, and privacy-hardened defaults.

> **Status:** Source repository (`0.2.3+8`). Android/iOS/desktop release binaries are not bundled in Git; see [Build & Verification](#build--verification) and [`docs/RELEASE_GATES.md`](docs/RELEASE_GATES.md).

---

## Table of Contents

- [Features](#features)
- [Architecture](#architecture)
- [Privacy & Security Model](#privacy--security-model)
- [Project Structure](#project-structure)
- [Requirements](#requirements)
- [Build & Verification](#build--verification)
- [Testing & Static Audits](#testing--static-audits)
- [Documentation](#documentation)
- [License & Attribution](#license--attribution)

---

## Features

- **Messaging & Media:** Chats, channels, groups, folders, scheduled messages, reactions, polls, stories, voice & video notes, photo/video editors, file downloads, and WebApps.
- **Calls:** WebRTC voice and video calls with configurable ICE/relay policy in [`CallSession`](lib/core/calls/call_session.dart).
- **In-Process Rust Transport (`libenet_pulse`):** Custom packet framing with MessagePack serialization, Zstd/LZ4 compression, TLS (rustls), and DoH support (`external-doh` opt-in feature).
- **Local Message Encryption (`libenet_crypto`):** Argon2id + ChaCha20-Poly1305 encryption encoded as lowercase Cyrillic base32.
- **Nebula Theme Studio & Per-Chat Skins:** 8 theme presets, 14 user-editable element colors, panel/message alpha, independent corner radii, optional shader-backed glass (`shaders/liquid_glass.frag`), per-chat local themes, and a WCAG contrast assistant ([`docs/NEBULA_THEME_STUDIO.md`](docs/NEBULA_THEME_STUDIO.md), [`docs/NEBULA_CHAT_THEMES_AND_ACCESSIBILITY.md`](docs/NEBULA_CHAT_THEMES_AND_ACCESSIBILITY.md)).
- **Nebula Studio & Developer Lab:** Hidden 7-tap developer menu, bounded local search across cached messages/edits, session-scoped protocol metadata inspector, background health view, and an opt-in local deleted-message archive ([`docs/NEBULA_STUDIO_2026-12-12.md`](docs/NEBULA_STUDIO_2026-12-12.md), [`docs/DEVELOPER_LAB.md`](docs/DEVELOPER_LAB.md)).
- **Privacy Center v2:** One-tap Strict Privacy profile, opt-in phonebook access, redacted Android notifications (Dart + native), Android `FLAG_SECURE` screenshot/recents protection, app-switcher privacy mask, local PIN lock (PBKDF2 + OS secure storage), and external link confirmation guard ([`docs/PRIVACY_CENTER.md`](docs/PRIVACY_CENTER.md)).

---

## Architecture

LibeNet Nebula follows a layered architecture:

```text
UI (lib/frontend/)
  ├── screens/  — auth/, chats/, contacts/, calls/, profile/, stories/
  ├── widgets/  — reusable UI components & bubbles
  └── design/   — Nebula design tokens, components, scoped chat themes
        │
        ▼
State & Backend (lib/backend/, lib/models/)
  ├── api.dart  — session lifecycle: connect, handshake, ping, reconnect
  └── modules/  — account, messages, chats, contacts, calls, folders, cloud_storage
        │
        ▼
Core & Storage (lib/core/)
  ├── transport/ / protocol/ — packet framing & dispatcher
  ├── storage/               — SQLite (sqflite / opt-in SQLCipher), secure token & draft storage
  ├── crypto/                — local encryption caches & photo crypto
  └── privacy/               — media URL policy, link guard, Privacy Center preferences
        │
        ▼
Native Rust Crates (native/)
  ├── libenet_bridge/        — Flutter Rust Bridge (FRB) FFI bindings
  ├── libenet_pulse/         — Rust network protocol & transport core
  └── libenet_crypto/        — Argon2id + ChaCha20-Poly1305 local crypto crate
```

**Data flow:**
- Outgoing: `UI` → `backend/modules/` → `api.dart` → `libenet_bridge` → `libenet_pulse` → Server
- Incoming: Server → `libenet_pulse` → `libenet_bridge` → `backend/modules/` → `UI`

---

## Privacy & Security Model

- **No Android Backups / Cleartext:** `android:allowBackup="false"`, Android 12+ backup/transfer rules exclude app databases and preferences, and cleartext HTTP traffic is blocked.
- **No VPN Bypass:** VPN interface detection and VPN-bypass routing have been removed; traffic follows the system route ([`docs/VPN_PRIVACY.md`](docs/VPN_PRIVACY.md)).
- **Opt-In Telemetry & Push:** Wire logs are disabled by default; `libenet` flavor (`app.libenet.nebula`) ships without Firebase/FCM credentials and uses native FKM socket notifications unless explicitly configured.
- **Redacted Notifications:** Message text, sender names, caller identity, and avatars are redacted by default in Android notifications before the Flutter engine starts.
- **Limitations:** MAX service operators can still observe IP connections, session metadata, and server-side traffic. Local SQLite is unencrypted by default unless experimental opt-in SQLCipher is enabled ([`docs/SQLCIPHER_MIGRATION.md`](docs/SQLCIPHER_MIGRATION.md)). See [`docs/PRIVACY.md`](docs/PRIVACY.md) for full details.

---

## Project Structure

| Path | Description |
| --- | --- |
| `lib/` | Flutter application source (UI, backend modules, core, l10n, models) |
| `native/libenet_pulse/` | Vendored Rust network protocol & transport crate |
| `native/libenet_bridge/` | Dart/Rust FFI plugin (`flutter_rust_bridge`) |
| `native/libenet_crypto/` | Rust Argon2id + ChaCha20-Poly1305 local encryption crate |
| `test/` | Flutter unit and widget tests |
| `integration_test/` | Device integration tests (e.g., SQLCipher) |
| `scripts/` | Python static security/privacy/contract audit scripts and build helpers |
| `shaders/` | Custom GLSL fragment shaders (`liquid_glass.frag`) |
| `tool/` | Asset & Lottie morph icon generators (`make_morph_icons.py`) |
| `docs/` | Architecture, privacy, release gates, and design documentation |

---

## Requirements

- **Flutter / Dart:** Dart SDK `^3.10.4` (CI uses Flutter `3.44.3`, see [`.github/workflows/verify.yml`](.github/workflows/verify.yml))
- **Rust:** `rustup` + `cargo` (with Android targets for Android builds: `aarch64-linux-android`, `armv7-linux-androideabi`, `x86_64-linux-android`)
- **Android Builds:** Android SDK + NDK, JDK 17 (`-Xmx4096m`)
- **Python 3:** For running static audit scripts in `scripts/`
- **Desktop / Submodules:** `git submodule update --init --recursive` (or `bash scripts/prepare_native.sh` for `rlottie`)

---

## Build & Verification

### 1. Prepare Dependencies & Localization

```sh
flutter pub get
flutter gen-l10n
```

### 2. Android Build

Run the verified debug build script (runs static audits, analysis, tests, and debug APK build):

```sh
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
bash scripts/build_android_verified.sh
```

For a signed release APK/AAB, configure `android/key.properties` outside version control (release builds fail closed if signing keys are missing — never falls back to a debug key):

```sh
flutter build apk --release --flavor nebula --obfuscate --split-debug-info=build/symbols
```

### 3. Build Flavors

| Flavor | Application ID | Push Notifications |
| --- | --- | --- |
| `libenet` (default) | `app.libenet.nebula` | Native FKM socket notifications (no FCM) |
| `oneme` | `ru.oneme.app` | Firebase Cloud Messaging (requires your own Firebase config & `--dart-define=LIBENET_ENABLE_FCM=true`) |

### 4. Linux Desktop Integration

After placing the Linux build binary in `PATH`, run:

```sh
./scripts/install_linux_desktop.sh
```

---

## Testing & Static Audits

Run Flutter analysis and tests:

```sh
flutter analyze
flutter test
```

Run Rust unit & integration tests:

```sh
cargo test --manifest-path native/libenet_pulse/Cargo.toml --all-features
cargo test --manifest-path native/libenet_crypto/rust/Cargo.toml
cargo test --manifest-path native/libenet_bridge/rust/Cargo.toml
```

Run Python static security, privacy, and contract audits:

```sh
python3 scripts/check_rebrand.py
python3 scripts/security_audit.py
python3 scripts/check_vpn_privacy.py
python3 scripts/check_sensitive_storage.py
python3 scripts/check_protocol_contract.py
python3 scripts/check_release_readiness.py
python3 scripts/check_integrated_release.py
```

---

## Documentation

- [`ATTRIBUTION.md`](ATTRIBUTION.md) — Upstream attribution and license notices
- [`CHANGES_LIBENET.md`](CHANGES_LIBENET.md) — Fork changelog
- [`RELEASE_VERIFICATION.md`](RELEASE_VERIFICATION.md) — Release verification checklist
- [`docs/RELEASE_GATES.md`](docs/RELEASE_GATES.md) — Release gates & signing requirements
- [`docs/PRIVACY.md`](docs/PRIVACY.md) & [`docs/PRIVACY_CENTER.md`](docs/PRIVACY_CENTER.md) — Privacy architecture & guarantees
- [`docs/NEBULA_VISUAL_LANGUAGE.md`](docs/NEBULA_VISUAL_LANGUAGE.md) — Visual design system

---

## License & Attribution

- **Source Code:** Licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [`LICENSE`](LICENSE). This is required because LibeNet Nebula is a derivative work of [KometTeam/Komet](https://github.com/KometTeam/Komet) (GPL-3.0) and [KometTeam/kolibri](https://github.com/KometTeam/kolibri) (MIT OR Apache-2.0).
- **Original Visual Assets & Branding:** Licensed under **CC BY-NC-SA 4.0 (Non-Commercial)** — see [`LICENSE-ASSETS.md`](LICENSE-ASSETS.md).

See [`ATTRIBUTION.md`](ATTRIBUTION.md) for full upstream credits.
