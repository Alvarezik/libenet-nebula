# Compatibility maintenance: MAX and libenet_pulse

## Reality of future updates

A reverse-engineered client is not automatically compatible with future
server changes. Protocol opcode, framing, handshake, device checks and
server feature gates may change. Renaming Kolibri to `libenet_pulse` does not
add compatibility. Do not promise the user that every MAX release will work.

## Reproducible maintenance route

1. Keep exact revisions of vendor sources, Dart FFI generator and Rust
   dependencies pinned in repository manifests and lockfiles.
2. CI runs static privacy/identity checks, Flutter analysis/tests, Rust
   tests/checks and a debug APK build for every change.
3. Weekly upstream job queries `KometTeam/Komet` and `KometTeam/kolibri`
   `main` heads and compares them to `docs/upstream_observation.json`.
   Any change fails the check and requires a manual review. The observed
   SHA values are NOT proof of the revision inside the user's ZIPs.
4. For each protocol upgrade: make one adapter change, use a local mock
   transport first, compare request and response behaviors, verify ABI and
   generated Dart/Rust FFI code before updating release binaries.
5. After server-side drift, isolate the affected feature (e.g. calls)
   rather than disabling the whole client. Present an explicit error.
6. Test on an owner-controlled MAX account and device: login, reconnect,
   chat, contacts, media, calls, mini-apps, link handlers, push. No tests
   have been performed here against the live MAX service.
7. Use signed release builds, support rollback and inspect permission
   changes before distributing an APK. Release keys are not bundled.

## Open Client API and state identity

Official MAX Open Client API requires developer enrollment and may place
restrictions on third-party products. It should be considered only after
obtaining App-ID and permitted API docs. Digital ID and Госуслуги access
require separate verified authorization; their integration is not equivalent
to general messaging client access. No bypass of device attestation, original
app identity or official state validation is implemented here.

## Links for further work

- https://github.com/KometTeam/Komet
- https://github.com/KometTeam/kolibri
- https://legal.max.ru/openclient-docs
