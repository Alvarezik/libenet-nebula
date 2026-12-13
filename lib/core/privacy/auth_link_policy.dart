/// Narrow validation of links used in identity and government flows.
/// Do not trust a URL merely because it contains `max.ru` in a query/path.
abstract final class AuthLinkPolicy {
  static bool _within(String host, String base) {
    return host == base || host.endsWith('.$base');
  }

  static bool isSecureWebUrl(Uri? uri) =>
      uri != null && uri.scheme.toLowerCase() == 'https' &&
      uri.userInfo.isEmpty && uri.host.isNotEmpty;

  static bool isSameWebOrigin(Uri? candidate, Uri? expected) =>
      isSecureWebUrl(candidate) && isSecureWebUrl(expected) &&
      candidate!.host.toLowerCase() == expected!.host.toLowerCase() &&
      candidate.port == expected.port;

  static bool isMaxService(Uri? uri) =>
      uri != null && uri.scheme.toLowerCase() == 'https' &&
      uri.userInfo.isEmpty && uri.host.isNotEmpty &&
      _within(uri.host.toLowerCase(), 'max.ru');

  static bool isGosuslugi(Uri? uri) =>
      uri != null && uri.scheme.toLowerCase() == 'https' &&
      uri.userInfo.isEmpty && uri.host.isNotEmpty &&
      _within(uri.host.toLowerCase(), 'gosuslugi.ru');

  static bool isOfficialCallback(Uri? uri) =>
      uri != null && isMaxService(uri) &&
      (uri.host.toLowerCase() == 'max.ru' ||
          uri.host.toLowerCase() == 'www.max.ru') &&
      uri.queryParameters['externalCallback'] == '1';
}
