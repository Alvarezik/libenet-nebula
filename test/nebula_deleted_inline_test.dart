import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:libenet_nebula/backend/modules/messages.dart';
import 'package:libenet_nebula/core/privacy/nebula_deleted_archive.dart';
import 'package:libenet_nebula/core/storage/account_data_scope.dart';
import 'package:libenet_nebula/frontend/widgets/nebula_deleted_message_tile.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AccountDataScope.bind(10);
    NebulaDeletedArchive.showInline.value = true;
    NebulaDeletedArchive.inlineStyle.value = NebulaDeletedInlineStyle.glass;
    NebulaDeletedArchive.inlineOpacity.value = 82;
    NebulaDeletedArchive.showBadge.value = true;
    NebulaDeletedArchive.showDeletedTime.value = true;
  });

  tearDown(() {
    AccountDataScope.bind(null);
    NebulaDeletedArchive.showInline.value = true;
    NebulaDeletedArchive.inlineStyle.value = NebulaDeletedInlineStyle.glass;
    NebulaDeletedArchive.inlineOpacity.value = 82;
    NebulaDeletedArchive.showBadge.value = true;
    NebulaDeletedArchive.showDeletedTime.value = true;
  });

  const archived = CachedMessage(
    id: 'msg-1', accountId: 10, chatId: 60, senderId: 90,
    text: 'Сохранённое сообщение', time: 1700000000000, deleted: true,
    deletedAt: 1700000010000,
    archivedMedia: ['aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.jpg'],
  );

  Future<void> showBubble(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: NebulaDeletedMessageTile(
        message: archived, isMe: false, chatType: 'CHAT', senderName: 'Тестовый автор')),
    ));
  }

  testWidgets('deleted glass bubble displays locally saved text and sender', (tester) async {
    await showBubble(tester);
    expect(find.text('Сохранённое сообщение'), findsOneWidget);
    expect(find.text('Тестовый автор'), findsOneWidget);
    expect(find.textContaining('ЛОКАЛЬНАЯ КОПИЯ'), findsOneWidget);
    expect(find.textContaining('Медиа в архиве'), findsOneWidget);
  });

  testWidgets('compact bubble hides text but still marks deletion', (tester) async {
    NebulaDeletedArchive.inlineStyle.value = NebulaDeletedInlineStyle.compact;
    await showBubble(tester);
    expect(find.text('Сохранённое сообщение'), findsNothing);
    expect(find.textContaining('Удалено · открыть копию'), findsOneWidget);
  });

  testWidgets('inline rendering can be hidden without deleting archive', (tester) async {
    NebulaDeletedArchive.showInline.value = false;
    await showBubble(tester);
    expect(find.text('Сохранённое сообщение'), findsNothing);
    expect(find.byType(SizedBox), findsWidgets);
  });

  testWidgets('switching accounts hides cached deleted content immediately', (tester) async {
    await showBubble(tester);
    expect(find.text('Сохранённое сообщение'), findsOneWidget);
    AccountDataScope.bind(11);
    await tester.pump();
    expect(find.text('Сохранённое сообщение'), findsNothing);
  });

  testWidgets('badge can be disabled independently of preservation', (tester) async {
    NebulaDeletedArchive.showBadge.value = false;
    await showBubble(tester);
    expect(find.textContaining('ЛОКАЛЬНАЯ КОПИЯ'), findsNothing);
    expect(find.text('Сохранённое сообщение'), findsOneWidget);
  });

  test('appearance settings round-trip and clamp opacity', () async {
    await NebulaDeletedArchive.setShowInline(false);
    await NebulaDeletedArchive.setInlineStyle(NebulaDeletedInlineStyle.muted);
    await NebulaDeletedArchive.setInlineOpacity(4);
    await NebulaDeletedArchive.setShowBadge(false);
    await NebulaDeletedArchive.setShowDeletedTime(false);
    await NebulaDeletedArchive.load();
    expect(NebulaDeletedArchive.showInline.value, false);
    expect(NebulaDeletedArchive.inlineStyle.value, NebulaDeletedInlineStyle.muted);
    expect(NebulaDeletedArchive.inlineOpacity.value, 45);
    expect(NebulaDeletedArchive.showBadge.value, false);
    expect(NebulaDeletedArchive.showDeletedTime.value, false);
  });
}
