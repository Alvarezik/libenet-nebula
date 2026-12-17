import 'dart:convert';

import 'package:flutter/foundation.dart';

/// A bounded, memory-only diagnostics buffer. Never records MAX message bodies,
/// authorization payloads, contact lists, location, device identifiers or raw
/// socket frames. A server cannot enable it remotely.
enum NebulaSeverity { debug, info, warning, error }

enum NebulaLogSource {
  application,
  maxTransport,
  background,
  permissions,
  archive,
  security,
}

@immutable
class NebulaLogEvent {
  const NebulaLogEvent({
    required this.time,
    required this.source,
    required this.severity,
    required this.message,
  });

  final DateTime time;
  final NebulaLogSource source;
  final NebulaSeverity severity;
  final String message;

  String get line =>
      '${time.toIso8601String()} [${severity.name.toUpperCase()}] '
      '[${source.name}] $message';
}

/// Strips common identifiers before a user can copy diagnostics. Event callers
/// must additionally avoid passing message bodies or arbitrary server payloads.
String scrubNebulaDiagnostic(String input) {
  var result = input;
  result = result.replaceAll(
    RegExp(r'\b(bearer\s+)[a-z0-9._~+/=-]+', caseSensitive: false),
    r'$1[redacted]',
  );
  result = result.replaceAll(
    RegExp(r'\b(token|password|secret|authorization|cookie|session|deviceid|otp|pin)\s*[:=]\s*[^\s,;&]+', caseSensitive: false),
    '[redacted-field]',
  );
  result = result.replaceAll(
    RegExp(r'\b[A-Za-z0-9_-]{12,}\.[A-Za-z0-9_-]{12,}\.[A-Za-z0-9_-]{12,}\b'),
    '[redacted-jwt]',
  );
  result = result.replaceAll(
    RegExp(r'https?://[^\s]+', caseSensitive: false),
    '[url-redacted]',
  );
  result = result.replaceAll(
    RegExp(r'(?<!\d)\+?\d{10,15}(?!\d)'),
    '[number-redacted]',
  );
  return result.length > 350 ? '${result.substring(0, 350)}…' : result;
}

class NebulaDiagnostics extends ChangeNotifier {
  NebulaDiagnostics._();

  static final NebulaDiagnostics instance = NebulaDiagnostics._();
  static const int maxEvents = 1500;

  final List<NebulaLogEvent> _events = [];
  bool _captureEnabled = false;
  bool get captureEnabled => _captureEnabled;
  List<NebulaLogEvent> get events => List.unmodifiable(_events);

  void setCapture(bool enabled) {
    if (_captureEnabled == enabled) return;
    _captureEnabled = enabled;
    notifyListeners();
    if (enabled) {
      record(NebulaLogSource.application, NebulaSeverity.info,
        'Локальная диагностика включена. Содержимое пакетов не записывается.');
    }
  }

  void record(NebulaLogSource source, NebulaSeverity severity, String message) {
    // Before opt-in retain no events whatsoever, even errors. Nothing is
    // written to disk or sent to a telemetry endpoint.
    if (!_captureEnabled) return;
    _events.add(NebulaLogEvent(
      time: DateTime.now(),
      source: source,
      severity: severity,
      message: scrubNebulaDiagnostic(message),
    ));
    if (_events.length > maxEvents) {
      _events.removeRange(0, _events.length - maxEvents);
    }
    notifyListeners();
  }

  void failure(NebulaLogSource source, String action, Object error) {
    // Keep exception *type*, not exception.toString() which may include
    // credentials, message content, URLs and raw server replies.
    record(source, NebulaSeverity.error, '$action: ${error.runtimeType}');
  }

  void clear() {
    _events.clear();
    notifyListeners();
  }

  List<NebulaLogEvent> select({
    String search = '',
    NebulaSeverity? minimum,
    NebulaLogSource? source,
  }) {
    final query = search.trim().toLowerCase();
    return List.unmodifiable(_events.where((event) {
      if (minimum != null && event.severity.index < minimum.index) return false;
      if (source != null && event.source != source) return false;
      return query.isEmpty || event.line.toLowerCase().contains(query);
    }));
  }

  String exportText(List<NebulaLogEvent> selected) {
    // Export only the filtered selection; never touch the clipboard implicitly.
    final header = {
      'tool': 'LibeNet Nebula local diagnostics',
      'generated': DateTime.now().toIso8601String(),
      'count': selected.length,
      'scope': 'only this client; no MAX server-side logs',
      'payloads': 'never collected',
    };
    return '${jsonEncode(header)}\n${selected.map((e) => e.line).join('\n')}';
  }
}
