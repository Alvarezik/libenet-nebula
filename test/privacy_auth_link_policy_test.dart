import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/privacy/auth_link_policy.dart';
import 'package:libenet_nebula/core/privacy/privacy_guard.dart';

void main() {
  test('diagnostic and wire tracing are off by default', () {
    expect(PrivacyGuard.localDiagnostics, isFalse);
    expect(PrivacyGuard.enableWireLogging, isFalse);
  });

  test('Digital ID host validation rejects lookalike URLs', () {
    for (final raw in [
      'http://max.ru/?externalCallback=1',
      'https://max.ru.evil.example/?externalCallback=1',
      'https://evil.example/path/max.ru?externalCallback=1',
      'https://max.ru@evil.example/?externalCallback=1',
      'javascript:alert(1)',
      'https://www.gosuslugi.ru.evil.example/',
    ]) {
      final uri = Uri.parse(raw);
      expect(AuthLinkPolicy.isOfficialCallback(uri), isFalse, reason: raw);
      expect(AuthLinkPolicy.isMaxService(uri), isFalse, reason: raw);
      expect(AuthLinkPolicy.isGosuslugi(uri), isFalse, reason: raw);
    }
  });

  test('only official HTTPS callback hosts are accepted', () {
    expect(AuthLinkPolicy.isOfficialCallback(
      Uri.parse('https://max.ru/?externalCallback=1')), isTrue);
    expect(AuthLinkPolicy.isOfficialCallback(
      Uri.parse('https://www.max.ru/?externalCallback=1')), isTrue);
    expect(AuthLinkPolicy.isOfficialCallback(
      Uri.parse('https://max.ru/?externalCallback=0')), isFalse);
    expect(AuthLinkPolicy.isOfficialCallback(
      Uri.parse('https://digital-id.max.ru/?externalCallback=1')), isFalse);
  });

  test('HTTPS same-origin navigation and WebAppData policy', () {
    final base = Uri.parse('https://mini.example.test/start#WebAppData=sensitive');
    expect(AuthLinkPolicy.isSameWebOrigin(
      Uri.parse('https://mini.example.test/page'), base), isTrue);
    expect(AuthLinkPolicy.isSameWebOrigin(
      Uri.parse('https://sub.mini.example.test/'), base), isFalse);
    expect(AuthLinkPolicy.isSameWebOrigin(
      Uri.parse('http://mini.example.test/'), base), isFalse);
    expect(AuthLinkPolicy.isSameWebOrigin(
      Uri.parse('https://mini.example.test:444/'), base), isFalse);
    expect(AuthLinkPolicy.isSameWebOrigin(
      Uri.parse('https://evil.example/'), base), isFalse);
    expect(AuthLinkPolicy.isSecureWebUrl(
      Uri.parse('https://name:pass@mini.example.test/')), isFalse);
  });

  test('Gosuslugi host is never inferred by a substring', () {
    expect(AuthLinkPolicy.isGosuslugi(
      Uri.parse('https://esia.gosuslugi.ru/')), isTrue);
    expect(AuthLinkPolicy.isGosuslugi(
      Uri.parse('https://gosuslugi.ru.attacker.test/')), isFalse);
  });
}
