# Deleted Messages — LibeNet Nebula (source candidate)

## What changed

- **Nebula Lab → Удалёнки** has one opt-in switch for archiving, separately from an inline show/hide switch. Existing archived records remain accessible in the private explorer when inline display is off.
- Three presentation styles are available in direct dialogs, groups, and comments: **Nebula Glass**, **muted/strikethrough**, and **compact marker**. Opacity 45–100%, badge, and deletion timestamp are separate controls. The default is Glass at 82% opacity.
- Inline bubbles show locally retained text and the local-media count. Tapping one opens the local copy and offline file previews. Ordinary network-backed attachment widgets are never instantiated for deleted messages, so the UI never attempts an after-deletion media fetch.
- A separate explorer groups deletions **by sender** and **by conversation**, supports combined sender+chat filtering, local text search, 70-item pagination, and saved-media previews. All database lookups enforce the active `account_id`. Archive entries can be cleared for one sender, one chat or their intersection after explicit confirmation.
- When receiving a deletion event, the live chat reloads the final **stored** snapshot and timestamp instead of relying on stale in-memory data.
- Fixed a critical history-sync bug: `AppDatabase.saveMessages` no longer uses `INSERT OR REPLACE` for messages. It retains `deleted`, `deleted_at`, `archived_media`, and local text/payload privacy choices when a server history refresh overlaps an archived record. No foreign-key cascades from REPLACE.
- Inline deleted content is non-interactive with server-side actions: no forward, reaction, pin, reply-swipe or server deletion of the already-removed item. Local archive viewing remains possible.

## Privacy and limits

- The archive is **off by default**. Existing options determine whether text and locally cached attachments are retained; opacity is a *display* setting, not encryption.
- A deleted message can be preserved only after this client actually received it. Media are saved only if previously cached; no server retrieval or reconstruction of unseen messages occurs.
- Deletion timestamps may be unknown on migrated legacy rows; such timestamps are labelled accordingly.
- Old accounts' archive data must never show up after switching accounts. The detail screen rechecks the active account before reading or opening a file.
- The main SQLite database remains plaintext in the default build; experimental mobile SQLCipher still requires on-device tests and a safe migration plan. The archived files also are not independently encrypted; enabling archive retains data that senders intended to remove. Device-lock protection is strongly recommended.
- Clipboard actions are explicit; the device clipboard can be exposed to other software. Local sender names come from the current account's contact cache, not from an extra network request.
- Full remote MAX server logs, guaranteed recovery of deleted media, and reliable background capture after OS process termination are **not** possible.

## Validation

```sh
python3 scripts/check_deleted_archive_explorer.py
python3 scripts/check_developer_suite.py
python3 scripts/check_dart_source_shape.py
flutter pub get
flutter analyze
flutter test test/nebula_deleted_inline_test.dart
flutter test
flutter build apk --debug --flavor nebula
```

The Python script verifies scoped SQL grouping and account-isolation on SQLite with `foreign_keys=0` and `foreign_keys=1`. It does not compile Dart or replace live-device testing.

### Required physical-device regression

1. Enable archiving, generate a deletion after receiving messages in a dialog, then in a group. Verify Glass/muted/compact styles, opacity, badge, and timestamp; verify only cached media open.
2. Switch accounts while an archive view or media sheet is open. Verify no old-account content is accessible.
3. Receive the same deletion through chat and FKM. Verify idempotence and no duplicated attachments.
4. Refresh chat history after deletion. The preserved record and media must remain archived. Test sender ID shared across two local accounts.
5. Toggle inline display off, verify the archive still exists, and then purge only one sender and one conversation. Verify unaffected records remain.
6. Turn off archive. Verify new deletion events remove messages normally, while existing copies remain until user explicitly clears them.
7. Test under Android battery restrictions and VPN, noting that the OS may stop background listeners.
8. Test a user with 1,000+ archived items for page loading and scroll performance.

**NOT VERIFIED IN THIS ENVIRONMENT:** Flutter/Rust compilation, Android APK, backend MAX notifications, actual WebRTC/VPN, iOS device behavior.
