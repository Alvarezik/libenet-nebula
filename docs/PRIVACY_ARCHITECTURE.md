# Privacy architecture and remaining limitations

## User-controlled controls

- Opt-in phonebook integration, location permissions only for explicit features.
- Hide sender/text in notifications; native Android notification defaults also
  suppress message details before Flutter loads.
- Android `FLAG_SECURE` opt-in, iOS native app switcher privacy shield.
- Local PIN; own draft/message keys in OS secure storage. Device keychain
  protection has different properties than end-to-end encryption.
- No Android VPN detection or process-level VPN bypass in the modified app.
- Third-party DNS bootstrap is disabled by default; OS/VPN provides DNS.
- Google Fonts remote fetching disabled by default; local fonts available.
- The normal Firebase SDK is still in dependencies, but activation requires an
  explicitly configured build and consent. Validate the built APK independently.
- Separate media caches per account, located in OS cache (not backed up), with
  HTTPS-only remote downloads. Previously mixed-account flat cache is discarded.
- Recent download metadata held in OS secure storage per account. A failing
  keychain does not downgrade metadata into an unencrypted SharedPreferences file.
- Decrypted message/photo memory caches scoped to active account ID; stale
  async completions cannot repaint a different account.

## Important limitations

- **MAX servers still know the logged-in account, transport IP (including the
  VPN exit), destination routing and server-visible communication metadata.**
  An unofficial client cannot guarantee server-side anonymity or E2EE for
  ordinary MAX messages.
- App traffic through VPN is controlled by OS routing; live lock-down network
  captures are required to verify there is no bypass on the target device.
- WebRTC may expose host and STUN candidates even when transport uses VPN; live
  ICE tests are mandatory. No untested relay-only policy is forced in this build
  because this could break all calls when the server does not supply TURN.
- Main SQLite database is **not SQLCipher-encrypted**. It is app-sandboxed and
  excluded from normal platform backup, but plaintext may be accessible on
  compromised/rooted devices. Future migration must preserve WAL, check
  integrity, handle crashes, and never delete the only valid copy.
- Phone OS, vendor firmware, proxy, ISP and government providers may collect
  their own data outside the client's source code and permissions.
- No full mobile dynamic traffic audit, SAST or external red-team evaluation has
  been performed yet. Do not market the build as "zero tracking".

## Build safety

Pinned `rlottie` revision comes from the original Komet Git submodule. The
release Gradle task requires a private keystore, never the default debug key.
Always preserve GPL-3.0 source and the original dependency notices.
