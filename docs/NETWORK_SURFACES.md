# Network destinations and privacy review

This is a preliminary **source inspection**, not a packet capture. Some hosts are merely documentation strings and some destinations arrive dynamically from MAX servers or installed mini-app URLs. DNS, proxy, native libraries and links from user messages can introduce destinations that do not appear literally in this source tree.

| Destination / family | Typical purpose | Privacy implications |
|---|---|---|
| `api2.oneme.ru`, `api.oneme.ru` | MAX client transport, protocol and Web Push | MAX server operator necessarily sees session/IP metadata. |
| `calls.okcdn.ru`, `videowebrtc.okcdn.ru`, STUN/TURN endpoints returned by server | Media signaling/calls | Call media and signaling may reveal connections to call infrastructure. |
| `web.max.ru`, `max.ru`, `digital-id.max.ru` | Official MAX links, optional in-app Digital ID WebView | Identity features have separate security rules. Only official links are exposed. |
| `gosuslugi.ru` subdomains | Government authorization handoff | Opened externally, and authorization/identity use requires legitimate service integration. |
| `api.github.com`, `github.com` | Update checking | Disabled unless the owner configures a Nebula releases repository. |
| `fonts.googleapis.com` and font URLs in returned CSS | *User-initiated* custom font download | Explicitly choosing a remote font contacts Google; startup does not fetch remote fonts. |
| Mini-app URLs supplied by MAX | User-requested WebApps | Third-party code/hosts cannot be treated as private or trusted automatically. Cross-origin pages do not inherit the mini-app JavaScript bridge. |
| User-opened links and media URLs | Download, previews, external browser | Depends on user actions, remote service, cache and preview preferences. |

Removed automatic third-party requests: `http://ip-api.com/` device-session IP lookup; debug avatar requests to `i.pravatar.cc`. Android no longer uses cleartext HTTP in its normal manifest. Firebase push is not provisioned and is opt-in only with the owner's own credentials.

## Required dynamic capture

1. Record DNS, TLS SNI and destination IP/ports of a clean release build at idle for 10 minutes and during 1:1 and group messaging.
2. Repeat with push, photo/video upload, voice and video calls, proxy on/off, a mini-app and Digital ID handoff.
3. Trace from first launch with *all* optional features disabled, then compare to user-triggered features.
4. Confirm that sensitive material is not in logs, analytics, backups, network traces outside the authorized service, or crash artifacts.

No measured `zero tracking` result is asserted until an independent audit completes.
