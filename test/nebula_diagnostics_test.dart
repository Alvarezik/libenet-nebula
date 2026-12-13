import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/diagnostics/nebula_diagnostics.dart';

void main() {
  setUp(() {
    NebulaDiagnostics.instance.setCapture(false);
    NebulaDiagnostics.instance.clear();
  });
  tearDown(() {
    NebulaDiagnostics.instance.setCapture(false);
    NebulaDiagnostics.instance.clear();
  });

  test('Off by default: no events or content retained', () {
    final log = NebulaDiagnostics.instance;
    log.record(NebulaLogSource.application, NebulaSeverity.error, 'secret');
    expect(log.events, isEmpty);
  });

  test('Redaction and bounded memory', () {
    final log = NebulaDiagnostics.instance..setCapture(true);
    log.record(NebulaLogSource.maxTransport, NebulaSeverity.error,
        'token=abc123456 password:12345 Bearer abcdefghijklmnop');
    expect(log.exportText(log.events), isNot(contains('abc123456')));
    expect(log.exportText(log.events), isNot(contains('12345')));
    expect(log.exportText(log.events), isNot(contains('abcdefghijklmnop')));
    for (var i = 0; i < NebulaDiagnostics.maxEvents + 40; i++) {
      log.record(NebulaLogSource.application, NebulaSeverity.debug, 'event $i');
    }
    expect(log.events.length, NebulaDiagnostics.maxEvents);
  });

  test('Filtering controls exported lines', () {
    final log = NebulaDiagnostics.instance..setCapture(true);
    log.record(NebulaLogSource.background, NebulaSeverity.warning, 'fkm_started');
    log.record(NebulaLogSource.maxTransport, NebulaSeverity.info, 'online');
    final selected = log.select(
      minimum: NebulaSeverity.warning,
      source: NebulaLogSource.background,
      search: 'fkm',
    );
    expect(selected.length, 1);
    expect(log.exportText(selected), contains('fkm_started'));
    expect(log.exportText(selected), isNot(contains('online')));
  });
}
