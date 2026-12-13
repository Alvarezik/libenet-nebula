import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:libenet_nebula/core/storage/archived_chats_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('local account purge retains other accounts and serializes clean state', () async {
    SharedPreferences.setMockInitialValues({});
    final archived = ArchivedChatsStore.instance;
    await archived.load();
    await archived.setArchived(42, 11, true);
    await archived.setArchived(420, 22, true);
    expect(archived.isArchived(42, 11), isTrue);
    expect(archived.isArchived(420, 22), isTrue);

    await archived.clearAccount(42);
    expect(archived.isArchived(42, 11), isFalse);
    expect(archived.isArchived(420, 22), isTrue);

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('archived_chats')!) as Map;
    expect(saved.containsKey('42/11'), isFalse);
    expect(saved['420/22'], isTrue);
  });

  test('rapid edits persist final value rather than stale snapshot', () async {
    final archived = ArchivedChatsStore.instance;
    final first = archived.setArchived(420, 33, true);
    final second = archived.setArchived(420, 33, false);
    await Future.wait([first, second]);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('archived_chats')!) as Map;
    expect(saved.containsKey('420/33'), isFalse);
    expect(saved['420/22'], isTrue);
  });

  test('repeated clear for already-purged account is harmless', () async {
    await ArchivedChatsStore.instance.clearAccount(42);
    expect(ArchivedChatsStore.instance.isArchived(420, 22), isTrue);
  });
}
