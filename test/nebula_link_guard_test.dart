import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/privacy/external_link_policy.dart';

void main() {
  test('normal HTTPS link is allowed without a network reputation request', () {
    final result = ExternalLinkPolicy.inspect(Uri.parse('https://example.org/path?secret=123'));
    expect(result.allowed, isTrue);
    expect(result.risk, ExternalLinkRisk.normal);
    expect(result.host, 'example.org');
    expect(result.reason, isNot(contains('123')));
  });

  test('HTTP, punycode and direct IPs receive explicit warnings', () {
    expect(ExternalLinkPolicy.inspect(Uri.parse('http://example.org')).risk,
        ExternalLinkRisk.insecureHttp);
    expect(ExternalLinkPolicy.inspect(Uri.parse('https://xn--e1afmkfd.xn--p1ai')).risk,
        ExternalLinkRisk.punycode);
    expect(ExternalLinkPolicy.inspect(Uri.parse('https://192.0.2.1')).risk,
        ExternalLinkRisk.ipAddress);
  });

  test('dangerous schemes and credential-bearing links are rejected', () {
    for (final url in [
      'javascript:alert(1)', 'data:text/html,hi', 'file:///etc/passwd',
      'https://user:password@trusted.example/path',
    ]) {
      expect(ExternalLinkPolicy.inspect(Uri.parse(url)).allowed, isFalse,
          reason: url);
    }
  });

  test('host suffix tricks do not get a trusted-host exception', () {
    final result = ExternalLinkPolicy.inspect(
      Uri.parse('https://max.ru.attacker.example/login'),
    );
    expect(result.host, 'max.ru.attacker.example');
    expect(result.risk, ExternalLinkRisk.impersonation);
  });
}
