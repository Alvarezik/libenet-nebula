# Feature coverage and proof status

Status definitions: SOURCE = relevant implementation is present, not
functionally validated; DISABLED = deliberately disallowed; UNKNOWN =
requires live verification, approval or fresh MAX server details.

| Feature | Evidence / source component | Current status |
|---|---|---|
| Login, sessions and reconnect | `lib/backend/api.dart`, `libenet_pulse` | SOURCE, runtime UNKNOWN |
| Private and group chats | `lib/backend/modules/messages.dart`, `chats.dart` | SOURCE, runtime UNKNOWN |
| Media uploads/downloads | `lib/backend/modules/file_uploader.dart` | SOURCE, runtime UNKNOWN |
| Contacts / folders / comments | `lib/backend/modules/` | SOURCE, runtime UNKNOWN |
| Stories / stickers / polls | `stories.dart`, `stickers.dart`, `polls.dart` | SOURCE, runtime UNKNOWN |
| Voice and video calls | `lib/core/calls/` and Rust signaling | SOURCE, runtime UNKNOWN |
| Mini-apps | `lib/frontend/screens/webapp/` | SOURCE, runtime UNKNOWN |
| Push notifications | FKM source, optional Firebase | SOURCE, platform UNKNOWN |
| Local message crypto | `native/libenet_crypto/` | SOURCE, no global E2EE guarantee |
| Official passport and identity documents | `digital_id_entry_screen.dart` | Native path DISABLED; external official link only |
| Govt ID QR / age confirmation | Official separate integration required | UNKNOWN / not claimed |
| Biometric / Gosuslugi authorization | External HTTPS official service | UNKNOWN / not claimed |
| All latest MAX functions | Needs current official API contract and live matrix | UNKNOWN |

Before adding an item as supported, demonstrate successful end-to-end test
on named MAX server/build, record evidence and add a regression test.

## Public comparison candidates (not merged)

- Komet upstream: https://github.com/KometTeam/Komet — main Flutter feature source.
- Kolibri upstream: https://github.com/KometTeam/kolibri — protocol and FFI upstream.
- MIN-Safe-MAX (listed in the community collection): focus on mobile privacy and permission restrictions; different architecture, no code copied.
- List of other MAX integrations and SDKs: https://github.com/RuslanStrogov/awesome-max-integrations.

The two latter projects are research pointers, not a claim they are secure or compatible. Features require specific tested code paths before inclusion.

## Privacy Center v2 feature preservation

No feature handlers for messaging, calls, stories, polls, photos, folders or mini-apps were removed in this source revision. The Android notification pipeline now defaults to generic labels, but retains calling, reply and notification-action codepaths. VPN bypass and interface scanning have been removed from the source. New government ID privileges have **not** been claimed or enabled. Operational status for every feature remains subject to a real build and live account tests.
