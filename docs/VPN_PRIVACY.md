# VPN-aware privacy guarantees (source-level)

## Behavior

- The Flutter session and `libenet_pulse` connect using the operating system's normal routing. No check is made for whether a VPN is active and the app does not bind to a physical interface or try to bypass a user-configured VPN.
- There is no VPN status upload feature or Android VPN detection platform channel in this fork. This is *not* proof that the remote service cannot infer VPN usage from the exit IP, latency, account or server-side data.
- Rust transport's third-party DNS-over-HTTPS fallback is now **disabled by default**. This avoids unexpected hostname queries to independent resolvers. It can be explicitly built with `--features external-doh` for developers who understand the privacy trade-off.
- Existing SOCKS5 / HTTP CONNECT proxy settings remain available as an *additional user-controlled choice*. No proxy is enabled automatically. If configured, that proxy can see connection destinations and potentially client IP.
- Android `ACCESS_NETWORK_STATE` is still present for app/system/plugin networking and does not imply that VPN state is transmitted. The final merged APK manifest and third-party dependencies must be audited on device.

## A user-visible VPN error is not necessarily from the client

An official service can block a connection, identify VPN exit-node IPs, reject certain regions, or change its authentication policy. Removing VPN detection from LibeNet Nebula cannot bypass such server decisions.

## Validation on Android device (not performed here)

1. Use a dedicated test account and turn on Android **Always-on VPN** and **Block connections without VPN** if supported.
2. Start Nebula while VPN is connected. Test account login, messages, file transfers, voice calls, and re-connect after toggling mobile data/Wi-Fi.
3. Capture DNS and outbound destinations with a VPN-local capture on a test device; verify no connections to any MAX service over the *physical* non-VPN link and no third-party DoH fallback.
4. Kill the VPN tunnel with block-without-VPN enabled. Confirm requests fail closed, not over cellular/Wi-Fi.
5. Inspect the final built APK and SDK initialization for unintended VPN inspection or network probes. Repeat after dependency upgrades.
6. If the server refuses VPN exit IPs, show a plain connectivity error. Never claim success by covertly using a non-VPN IP.

No release APK has been compiled or tested in this environment. These are source invariants only.
