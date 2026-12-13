import '../config/nebula_theme_config.dart';
import 'per_chat_json_store.dart';

/// A private, per-account chat skin. These are local display preferences;
/// the MAX protocol never receives them, and peers do not see them.
/// The stored snapshot remains valid if a named theme is deleted later.
class NebulaChatThemeStore extends PerChatJsonStore<NebulaThemeProfile> {
  NebulaChatThemeStore._()
      : super(
          prefsKey: 'libenet_nebula_chat_themes_v1',
          secure: true,
          fromJson: (raw) {
            if (raw is! String) return null;
            try {
              return NebulaThemeProfile.parse(raw);
            } on FormatException {
              return null;
            }
          },
          toJson: (value) => value.exportJson(),
        );

  static final instance = NebulaChatThemeStore._();

  NebulaThemeProfile? get(int accountId, int chatId) =>
      read(accountId, chatId);

  Future<void> set(int accountId, int chatId, NebulaThemeProfile profile) =>
      write(accountId, chatId, profile);

  Future<void> clear(int accountId, int chatId) =>
      write(accountId, chatId, null);
}
