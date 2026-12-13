import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/diagnostics/nebula_network_inspector.dart';

void main() {
  test('inspector captures only opt-in metadata', () {
    final monitor = NebulaNetworkInspector.instance;
    monitor.setEnabled(false);
    monitor.observe(outgoing: true, opcode: 12, command: 'request');
    expect(monitor.samples, isEmpty);
    monitor.setEnabled(true);
    monitor.observe(outgoing: true, opcode: 12, command: 'request');
    monitor.observe(outgoing: false, opcode: 12, command: 'error');
    expect(monitor.sent, 1);
    expect(monitor.received, 1);
    expect(monitor.exportFiltered(errorsOnly: true), contains('cmd=error'));
    expect(monitor.exportFiltered(errorsOnly: true), isNot(contains('cmd=request')));
    monitor.setEnabled(false);
    expect(monitor.samples, isEmpty);
    expect(monitor.sent, 0);
  });
  test('unsafe command labels normalized; bounded memory', () {
    final monitor = NebulaNetworkInspector.instance;
    monitor.setEnabled(true);
    monitor.observe(outgoing: true, opcode: -1, command: 'request');
    expect(monitor.samples, isEmpty);
    for (var i = 0; i < 330; i++) {
      monitor.observe(outgoing: false, opcode: i, command: 'sensitive');
    }
    expect(monitor.samples.length, NebulaNetworkInspector.sampleLimit);
    expect(monitor.samples.first.opcode, 30);
    expect(monitor.samples.last.command, 'other');
    monitor.setEnabled(false);
  });
}
