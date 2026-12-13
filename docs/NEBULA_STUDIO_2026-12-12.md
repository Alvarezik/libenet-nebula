# Nebula Studio · eight tools (source checkpoint, 12 December 2026)

## What changed

Nebula Studio is accessible through **Settings → Nebula Studio** and **LibeNet Nebula → Nebula Studio**. Its `SliverGrid` adapts to narrow and wide screens and avoids blur-based animations. Opening tools uses a short fade/slide transition; `MediaQuery.disableAnimations` disables that transition for accessibility.

| Requested feature | Source implementation | What is *not* proven or implemented |
|---|---|---|
| Archive Pro | Opens the existing per-account archive. Existing `edit_history` is now visible from local search results, with deleted/edit filters and date range. | No recovery of messages never received by the client. No automatic unencrypted external archive export. |
| Network Inspector | Opt-in, **RAM-only** bounded (300 samples) observation of regular request/response and push opcode + response class. Counters, error filter and filtered clipboard export. Automatically disabled on account switch. | Not raw network packets, wire bytes, DNS/IP inventory, or internal MAX server logs. |
| Background Engine | Current-process MAX session status, observed push/deletion counters, native FKM toggle, notification and battery status. | Android can kill background execution. This is not a new persistent service, and it cannot reconstruct missed events. |
| Privacy Vault | Honest SQLCipher build-flag status, PIN setup entry, switcher shield and optional screenshot protection in one page. | **SQLCipher remains experimental and off by default.** Archive attachments are not independently encrypted; no production-ready migrated vault is claimed. |
| Nebula UI 2.0 | New responsive dark-cosmic Studio landing page, shared LibeNet colors, low-overhead transitions and Reduce Motion support. | Full redesign of all legacy Komet screens is not claimed. |
| Local search | Read-only, per-account SQLite search over already received text and optionally edit history; literal wildcard escaping, optional deleted/edited flags and date range, bounded results. | No second FTS index to avoid storing a duplicate plaintext search corpus; no remote search or global cross-account mixing. |
| Privacy Monitor | Existing OS permission-status reader and Trust Center, both reachable from Studio. | Not full system-wide microphone or location access history; OS privileges do not expose it to this app. |
| Nebula Modules | Typed registry and navigation for the eight built-in tools, with no untrusted dynamic code execution. | Not a third-party executable plugin manager. |

## Privacy & account isolation

- Network observation is **off at startup** and never persists to disk. It observes only numeric operation codes and fixed, allowlisted command classes; it never reads payloads for its records. It also does not emit extra probes or contact another service.
- Switching accounts disables network capture and resets process-local background counters. The search screen invalidates pending results and clears its query on account switch, checks the active account again on every completed query, and never initiates a MAX request.
- `NebulaLocalSearch.find` rejects an empty query, invalid account IDs and caps SQL results at 100. The search UI requests 60; no independent FTS corpus is built.
- The last-release archive policy remains opt-in; local media are not downloaded again after deletion.

## How to verify

```sh
python3 scripts/check_nebula_studio.py
python3 scripts/check_sensitive_storage.py
python3 scripts/check_deleted_archive_integrity.py
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter build apk --debug --flavor nebula
cargo test --manifest-path native/libenet_pulse/Cargo.toml --all-features
```

`check_nebula_studio.py` runs a **real in-memory SQLite** regression test for account scoping, literal `%` escaping and optional search over prior edits. It also checks source wiring. It does not compile Dart or validate Android runtime behavior.

Device test scenarios still required: profile switch while search is pending, notifications with FKM on/off, process death, low-battery/background restrictions, SQLCipher legacy migration and rollback, WebRTC calls over a forced VPN route and long-running chat/attachment delivery on live MAX. All government identity flows require independently approved integration and are not part of this module set.
