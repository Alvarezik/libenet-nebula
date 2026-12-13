import '../storage/app_database.dart';

/// Search runs only over messages already cached by Nebula. No network call
/// and no secondary plaintext FTS index. Results are bounded and account-scoped.
abstract final class NebulaLocalSearch {
  static Future<List<Map<String, dynamic>>> find({
    required int accountId,
    required String text,
    int? chatId,
    int? senderId,
    DateTime? from,
    DateTime? until,
    bool deletedOnly = false,
    bool editsOnly = false,
    bool searchPreviousEdits = false,
    int limit = 60,
  }) {
    if (accountId <= 0 || text.trim().isEmpty) {
      return Future.value(const <Map<String, dynamic>>[]);
    }
    return AppDatabase.searchCachedMessages(
      accountId,
      text: text,
      chatId: chatId,
      senderId: senderId,
      from: from?.millisecondsSinceEpoch,
      until: until?.millisecondsSinceEpoch,
      deletedOnly: deletedOnly,
      editsOnly: editsOnly,
      searchPreviousEdits: searchPreviousEdits,
      limit: limit,
    );
  }
}
