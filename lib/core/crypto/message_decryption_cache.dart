import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../storage/chat_encryption_store.dart';
import '../storage/account_data_scope.dart';
import 'chat_crypto_service.dart';

enum MessageDecryptionState { decrypted, wrongKey }

@immutable
class MessageDecryption {
  final String? plaintext;
  final MessageDecryptionState state;

  const MessageDecryption.decrypted(String this.plaintext)
    : state = MessageDecryptionState.decrypted;

  const MessageDecryption.wrongKey()
    : plaintext = null,
      state = MessageDecryptionState.wrongKey;

  bool get isDecrypted => state == MessageDecryptionState.decrypted;
}

class MessageDecryptionCache {
  MessageDecryptionCache._() {
    ChatEncryptionStore.instance.revision.addListener(clear);
  }

  static final MessageDecryptionCache instance = MessageDecryptionCache._();

  static const int _maxEntries = 1000;

  final LinkedHashMap<String, ValueNotifier<MessageDecryption?>> _entries =
      LinkedHashMap();
  final Set<String> _inFlight = {};
  int _generation = 0;

  static String _key(int accountId, String messageId) =>
      '$accountId:$messageId';

  static final ValueNotifier<MessageDecryption?> _unscopedEmpty =
      ValueNotifier<MessageDecryption?>(null);

  ValueListenable<MessageDecryption?> listenableFor(
    String messageId, {
    int? accountId,
  }) {
    final effectiveId = accountId ?? AccountDataScope.activeId;
    if (effectiveId == null) return _unscopedEmpty;
    return _entryFor(_key(effectiveId, messageId));
  }

  ValueNotifier<MessageDecryption?> _entryFor(String messageId) =>
      _entries[messageId] ??= ValueNotifier<MessageDecryption?>(null);

  void _evictStale(String keep) {
    while (_entries.length > _maxEntries) {
      final oldest = _entries.keys.first;
      if (oldest == keep) break;
      _entries.remove(oldest);
    }
  }

  void seed(String messageId, String plaintext) {
    _entryFor(_key(AccountDataScope.requireAccountId(), messageId)).value =
        MessageDecryption.decrypted(plaintext);
  }

  void adopt(String fromMessageId, String toMessageId) {
    final accountId = AccountDataScope.requireAccountId();
    final value = _entries[_key(accountId, fromMessageId)]?.value;
    if (value != null) _entryFor(_key(accountId, toMessageId)).value = value;
  }

  void request({
    required int accountId,
    required int chatId,
    required String messageId,
    required String cipherText,
  }) {
    if (cipherText.isEmpty || AccountDataScope.activeId != accountId) return;
    if (!ChatCryptoService.instance.isEnabled(accountId, chatId)) return;
    final key = _key(accountId, messageId);
    if (_entryFor(key).value != null) return;
    if (!_inFlight.add(key)) return;
    _evictStale(key);
    unawaited(_resolve(
      accountId, chatId, key, cipherText,
      _generation, AccountDataScope.revision,
    ));
  }

  Future<void> _resolve(
    int accountId,
    int chatId,
    String key,
    String cipherText,
    int generation,
    int revision,
  ) async {
    try {
      final crypto = ChatCryptoService.instance;
      final result = await crypto.decrypt(accountId, chatId, cipherText);
      if (generation != _generation ||
          revision != AccountDataScope.revision ||
          AccountDataScope.activeId != accountId) {
        return;
      }
      if (result.isOk) {
        _entryFor(key).value = MessageDecryption.decrypted(result.text!);
        return;
      }
      switch (result.failure) {
        case CryptoFailure.wrongKey:
          _entryFor(key).value = const MessageDecryption.wrongKey();
        case CryptoFailure.noKey:
          if (await crypto.looksEncrypted(cipherText) &&
              generation == _generation &&
              revision == AccountDataScope.revision &&
              AccountDataScope.activeId == accountId) {
            _entryFor(key).value = const MessageDecryption.wrongKey();
          }
        case CryptoFailure.notEncrypted:
        case CryptoFailure.malformed:
        case CryptoFailure.unavailable:
        case null:
          break;
      }
    } finally {
      if (generation == _generation) _inFlight.remove(key);
    }
  }

  void clear() {
    _generation++;
    for (final entry in _entries.values) {
      entry.value = null;
    }
    _entries.clear();
    _inFlight.clear();
  }
}
