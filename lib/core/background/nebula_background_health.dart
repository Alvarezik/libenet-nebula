import 'package:flutter/foundation.dart';

/// Observes the lifecycle of this process, not Android's hidden system state.
/// No extra background service, wake lock or diagnostic network request.
class NebulaBackgroundHealth extends ChangeNotifier {
  NebulaBackgroundHealth._();
  static final instance = NebulaBackgroundHealth._();

  String _connection = 'unknown';
  DateTime? _lastOnline;
  DateTime? _lastPush;
  DateTime? _lastDeletion;
  int _pushCount = 0;
  int _deletionCount = 0;
  int _reconnectCount = 0;
  bool _wasOnline = false;

  String get connection => _connection;
  DateTime? get lastOnline => _lastOnline;
  DateTime? get lastPush => _lastPush;
  DateTime? get lastDeletion => _lastDeletion;
  int get pushCount => _pushCount;
  int get deletionCount => _deletionCount;
  int get reconnectCount => _reconnectCount;

  void sessionState(String state) {
    if (state == _connection) return;
    if (state == 'online') {
      if (_wasOnline) _reconnectCount++;
      _lastOnline = DateTime.now();
      _wasOnline = true;
    }
    _connection = state;
    notifyListeners();
  }

  void push({required bool deletion}) {
    _lastPush = DateTime.now();
    _pushCount++;
    if (deletion) {
      _lastDeletion = _lastPush;
      _deletionCount++;
    }
    notifyListeners();
  }

  void reset() {
    _connection = 'unknown';
    _lastOnline = null;
    _wasOnline = false;
    _pushCount = 0;
    _deletionCount = 0;
    _reconnectCount = 0;
    _lastPush = null;
    _lastDeletion = null;
    notifyListeners();
  }
}
