# LibeNet Nebula privacy and security model

## Scope and claims

This is source-level application hardening, NOT a no-tracking certification.
MAX servers, network providers, WebApps and external auth providers can still
observe metadata or data required to deliver their services. A client cannot
prevent the server from seeing account authentication, session timing or IP
addresses. End-to-end encryption of every MAX conversation is not established
by the presence of the separate optional LibeNet message crypto module.

## Defaults now set in the source

- Debug and wire logs are disabled by default, and local logs from the prior
  session diagnostics file are removed at application initialization.
- Flutter `debugPrint` output is suppressed without explicit DEBUG build opt-in.
- Native bridge wire-stream sink is not constructed unless explicitly enabled.
- Relaxed TLS certificate verification is rejected in normal builds.
- Android application backup and cleartext traffic are disabled.
- Unrequested HTTP IP-location lookup removed; random third-party avatar
  fetching removed.
- Mini-app WebViews do not allow third-party cookies, validate HTTPS URLs
  and isolate cross-origin navigation from the privileged bridge.
- External authentication links must be HTTPS with trusted hostname and
  explicit callback patterns; substrings in URL parameters do not qualify.
- Self online-status polling and new-link preview fetches default off.
- Digital ID private API app-ID impersonation and unapproved Android NFC card
  emulation are disabled; instead a separate UI routes to official services.

## Important residual risks

- Rust network and 3rd-party dependencies have not been independently audited.
- No live network capture / dynamic instrumentation has been run.
- Push notifications (when configured), optional media fetches and proxy
  infrastructure disclose data to their operators.
- WebApps run JavaScript and are separate trust boundaries; origin checks do
  not make the underlying third-party service trustworthy.
- Disabling automatic previews and polling does not prevent traffic generated
  by manually opened links, explicit user activity or required server pings.
- Disabling Android `allowBackup` does not make captured device data or server
  records disappear.

## Forensic verification required

1. Build from audited source, inspect final merged manifest and dependency SBOM.
2. Launch a test account and record DNS/TLS destinations while idle, calling,
   receiving a push, opening a mini-app, and viewing a document link.
3. Verify no plaintext credentials or document contents in platform logs,
   crash reports, backups, caches, downloads or notification previews.
4. Review each permission and WebView JavaScript bridge on Android and iOS.
5. Repeat when changing `libenet_pulse` or updating Flutter dependencies.

## Security disclosures

Do not send raw login cookies, state tokens, QR, identity scans or device
identifiers in issues. Report a reproducible minimal case with redacted logs.

## December 2026 hardening v2

See [PRIVACY_CENTER.md](PRIVACY_CENTER.md) for new opt-in contacts, native-guarded Android notifications, Android screenshot protection, VPN bypass removal and exact remaining risks. No live audit has been claimed.
