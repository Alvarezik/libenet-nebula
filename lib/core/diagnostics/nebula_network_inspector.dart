import 'package:flutter/foundation.dart';

/// Minimal client-side wire metadata. Disabled by default; no payloads,
/// sequence IDs, IP addresses, tokens, chat IDs, text or user-agent fields.
/// These samples cannot reveal what MAX does inside its own servers.
@immutable
class NebulaWireSample {
  const NebulaWireSample(this.time, this.outgoing, this.opcode, this.command);
  final DateTime time;
  final bool outgoing;
  final int opcode;
  final String command;
}

class NebulaNetworkInspector extends ChangeNotifier {
  NebulaNetworkInspector._();
  static final instance = NebulaNetworkInspector._();
  static const sampleLimit = 300;
  final List<NebulaWireSample> _samples = [];
  bool _enabled = false;
  int _sent = 0;
  int _received = 0;

  bool get enabled => _enabled;
  int get sent => _sent;
  int get received => _received;
  List<NebulaWireSample> get samples => List.unmodifiable(_samples);

  void setEnabled(bool value) {
    _enabled = value;
    if (!value) clear();
    notifyListeners();
  }

  void observe({required bool outgoing, required int opcode,
      required String command}) {
    if (!_enabled) return;
    if (opcode < 0 || opcode > 65535) return;
    // Command strings are chosen by the native bridge, never by payload.
    const allowed = {'request', 'ok', 'error', 'not_found', 'push'};
    final safeCommand = allowed.contains(command) ? command : 'other';
    if (outgoing) { _sent++; } else { _received++; }
    _samples.add(NebulaWireSample(DateTime.now(), outgoing, opcode, safeCommand));
    if (_samples.length > sampleLimit) _samples.removeAt(0);
    notifyListeners();
  }

  void clear() {
    _samples.clear();
    _sent = 0;
    _received = 0;
    notifyListeners();
  }

  String exportFiltered({bool errorsOnly = false}) {
    final lines = _samples.where((s) => !errorsOnly || s.command == 'error')
        .map((s) => '${s.time.toIso8601String()} '
            '${s.outgoing ? 'OUT' : 'IN'} opcode=${s.opcode} cmd=${s.command}');
    return 'LibeNet Nebula: on-device protocol metadata only; '
        'no MAX server logs, traffic content or personal identifiers.\n'
        '${lines.join('\n')}';
  }
}
