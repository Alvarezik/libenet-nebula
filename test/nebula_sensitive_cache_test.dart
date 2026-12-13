import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:libenet_nebula/backend/modules/messages.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('legacy contact cache is wiped and not restored', () async {
    SharedPreferences.setMockInitialValues({
      'contact_cache_v1': '{"7":{"n":"Sensitive Contact"}}',
    });
    await ContactCache.load();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('contact_cache_v1'), isFalse);
    expect(ContactCache.get(7), isNull);
    ContactCache.put(7, 'Session only');
    expect(ContactCache.get(7), 'Session only');
    ContactCache.clear();
    expect(ContactCache.get(7), isNull);
    expect(prefs.containsKey('contact_cache_v1'), isFalse);
  });
}
