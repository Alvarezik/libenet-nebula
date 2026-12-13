/// URL checks for links received through chats and untrusted mini-app content.
/// This guard does not transmit the URL to a remote reputation checker.
enum ExternalLinkRisk { normal, insecureHttp, punycode, ipAddress, impersonation, blocked }

class ExternalLinkDecision {
  const ExternalLinkDecision(this.risk, this.host, this.reason);

  final ExternalLinkRisk risk;
  final String host;
  final String reason;

  bool get allowed => risk != ExternalLinkRisk.blocked;
}

abstract final class ExternalLinkPolicy {
  static const _allowedSchemes = {'http', 'https'};

  static ExternalLinkDecision inspect(Uri? uri) {
    if (uri == null || uri.host.isEmpty ||
        !_allowedSchemes.contains(uri.scheme.toLowerCase()) ||
        uri.userInfo.isNotEmpty) {
      return const ExternalLinkDecision(
        ExternalLinkRisk.blocked, '', 'Недопустимая ссылка или схема URL',
      );
    }
    final host = uri.host.toLowerCase();
    if (host.contains('..') || host.endsWith('.') || host.contains('\\')) {
      return const ExternalLinkDecision(
        ExternalLinkRisk.blocked, '', 'Недопустимое доменное имя',
      );
    }
    if (uri.scheme.toLowerCase() == 'http') {
      return ExternalLinkDecision(
        ExternalLinkRisk.insecureHttp, host,
        'Соединение без HTTPS. Адрес и данные могут перехватываться.',
      );
    }
    bool officialDomain(String domain) => host == domain || host.endsWith('.$domain');
    if ((host.contains('max.ru') && !officialDomain('max.ru')) ||
        (host.contains('gosuslugi.ru') && !officialDomain('gosuslugi.ru')) ||
        (host.contains('oneme.ru') && !officialDomain('oneme.ru'))) {
      return ExternalLinkDecision(
        ExternalLinkRisk.impersonation, host,
        'Домен похож на официальный сервис, но ему не принадлежит.',
      );
    }
    if (host.split('.').any((part) => part.startsWith('xn--'))) {
      return ExternalLinkDecision(
        ExternalLinkRisk.punycode, host,
        'Адрес содержит Punycode: он может выглядеть как другой сайт.',
      );
    }
    if (RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$').hasMatch(host) ||
        (host.contains(':') && host.contains(RegExp(r'[0-9a-f]')))) {
      return ExternalLinkDecision(
        ExternalLinkRisk.ipAddress, host,
        'Ссылка ведёт на IP-адрес, а не на обычный домен.',
      );
    }
    return ExternalLinkDecision(
      ExternalLinkRisk.normal, host,
      'Сторонний сайт может видеть ваш IP-адрес и данные браузера.',
    );
  }
}
