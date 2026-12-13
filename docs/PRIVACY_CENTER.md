# LibeNet Nebula — Privacy Center v2

This is a source modification delivered for **review and testing**. It is not a runtime-validated claim of zero surveillance.

## What changed

| Control | Default | Scope | Notes |
|---|---|---|---|
| Device phonebook names | OFF | Android/iOS, local only | Contact permission is only requested after opt-in; disabling purges the in-memory cache. Does not affect MAX's server-side contact records. |
| Automatic URL preview | OFF | Client message preview | Prevents unrequested preview fetches. Manually opened URLs and mini-apps can still contact third parties. |
| FKM message text on Android notifications | HIDDEN | Dart and native notification renderer | Native fallback hides data even when a push arrives before Flutter is initialized. |
| FKM sender/chat names in Android notifications | HIDDEN | Dart and native notification renderer | Also avoids avatar and dynamic shortcut creation in the private mode. |
| FCM (if manually configured) notification text / sender | HIDDEN | Android native `LibeNetNotifier` | The default APK has no Firebase credentials and the Flutter FCM initialization flag is OFF. The Firebase dependency remains in the Flutter project; this is **not** proof of zero Google SDK code. |
| Screenshot protection | OFF | Android only | User opt-in. `FLAG_SECURE` applied before first frame on activity recreation. This prevents ordinary screenshots and recents thumbnails; it does not protect against an externally compromised device. |
| Optional self-online polling | OFF | Dart client | Preserves required session pings and manual actions. |
| System VPN route | FOLLOWED | Android | No VPN interface detection and no explicit bypass; server may still block known VPN IPs. |
| Wire traffic and application debug logs | OFF | Debug-only opt-in | Retains no normal local wire log. Other platform logs/dependencies require a device audit. |

**One-touch Strict Privacy** in `LibeNet Nebula > Центр приватности` disables phonebook names, link previews, notification details and self-online polling. On Android it also turns on screenshot protection after a confirmation dialog. Users can change every setting independently.

## Data flow & trust boundaries

1. **Phonebook**: `DeviceContactsService` checks user opt-in and Android/iOS contact permission. It only maps phone endings to on-device display names. It is not an assertion that other app flows never transmit contacts.
2. **Notifications**: FKM `FkmController` redacts text and sender before native. Native `LibeNetNotifier` independently checks preferences (default deny) before persisting/displaying sender, text or avatars. A privacy reduction clears the app's saved notification history, conversation shortcuts and currently tracked message notifications. Incoming and ongoing calls can still ring with a generic label.
3. **Screenshots**: The Android platform channel updates both the Activity window and native preferences. Changes survive Activity recreation. Other platforms are not claimed to implement screenshot blocking.
4. **Network**: The app still connects to MAX hosts for login and delivery. MAX can see account/session, IP and traffic timing. Calls, server-driven attachments and user-opened mini-apps can connect to additional destinations.
5. **Government features**: There is no claim that a third-party app may issue official verified document QR, complete native biometric verification or emulate the original MAX app. The built-in experimental Digital ID adapter remains disabled, with official-service handoff.

## Suggested runtime checks on a clean test phone

1. Install a debug APK signed with a test key. Start with `App Info > Permissions` denying Contacts, Microphone, Camera and Location.
2. Log into a throwaway test account. Verify chat navigation, message send/receive, stories, photo/voice/video media and calls work independently of optional phonebook and link previews.
3. Keep the app fully terminated, send one message and one call, and inspect both normal notifications and lockscreen/expanded notification: no sender, text or avatar should be visible unless consent toggles are enabled. Repeat using FKM and (if deliberately configured) FCM.
4. Enable preview/sender visibility, receive a message, then press Strict Privacy: verify active message notifications and cached history are cleared and new messages remain generic.
5. Enable Android screenshot protection. Verify screenshot and recents thumbnail blocking after Activity recreation and after an incoming call. Disable and confirm normal screenshot behavior returns.
6. Enable a VPN, verify the release build never binds its process to a non-VPN network. Capture destination IPs and DNS during login, idle, call, opening a mini-app, and OAuth handoff.
7. Inspect `adb logcat` and platform caches for tokens, incoming sharing URI strings, QR data, chat text and personal document identifiers. **This has not yet been done for the archive.**

## What is not proven

- No runtime Flutter/Cargo/Android build or test-device execution was available in the authoring environment.
- No packet capture, backend privacy audit, independent cryptographic review, binary SBOM, merged-manifest review or server contract for future MAX versions.
- `firebase_core` / `firebase_messaging` are still build dependencies, despite default-disabled initialization and an Android manifest provider removal for the Nebula flavor; inspect the merged manifest and runtime traffic before claiming "no third-party network".
- Other installed apps, device OS providers, MAX and Gov services can receive network metadata under their own rules.

These caveats prevent using **"zero tracking"** as a certified product claim. A much narrower claim — "no LibeNet-operated ad tracking or analytics intentionally added by this fork" — is supported by the current source review, pending external dependency and runtime audit.
