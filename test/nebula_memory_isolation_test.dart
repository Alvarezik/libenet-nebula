import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/storage/account_data_scope.dart';
import 'package:libenet_nebula/core/crypto/message_decryption_cache.dart';
import 'package:libenet_nebula/core/crypto/encrypted_photo_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    MessageDecryptionCache.instance.clear();
    EncryptedPhotoCache.instance.clear();
    AccountDataScope.bind(null);
  });

  test('plaintext decryption cache never crosses account boundaries', () {
    AccountDataScope.bind(101);
    final decrypted = MessageDecryptionCache.instance;
    decrypted.seed('shared-message-id', 'private to 101');
    expect(decrypted.listenableFor('shared-message-id').value?.plaintext,
        'private to 101');

    AccountDataScope.bind(202);
    expect(decrypted.listenableFor('shared-message-id').value, isNull);
    decrypted.seed('shared-message-id', 'private to 202');
    expect(decrypted.listenableFor('shared-message-id').value?.plaintext,
        'private to 202');

    AccountDataScope.bind(101);
    expect(decrypted.listenableFor('shared-message-id').value?.plaintext,
        'private to 101');
  });

  test('adopting temporary message IDs is account scoped', () {
    AccountDataScope.bind(10);
    final decrypted = MessageDecryptionCache.instance;
    decrypted.seed('draft-1', 'secret');
    AccountDataScope.bind(20);
    decrypted.adopt('draft-1', 'sent-1');
    expect(decrypted.listenableFor('sent-1').value, isNull);
  });

  test('decrypted media previews are keyed to the selected account', () {
    AccountDataScope.bind(501);
    final first = EncryptedPhotoCache.instance.listenableFor('photo-6');
    AccountDataScope.bind(502);
    final second = EncryptedPhotoCache.instance.listenableFor('photo-6');
    expect(identical(first, second), isFalse);
  });
}
