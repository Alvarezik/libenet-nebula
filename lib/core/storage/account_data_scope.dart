import 'package:flutter/foundation.dart';

import '../diagnostics/nebula_network_inspector.dart';
import '../background/nebula_background_health.dart';

/// The identity of the account whose *local* private data is currently visible.
///
/// This scope is deliberately independent of the network transport.  A cache
/// must never fall back to another account's data when the active account is
/// unknown (e.g. during logout or on startup before token storage loads).
abstract final class AccountDataScope {
  static int? _activeId;
  /// Account changes must instantly invalidate private archive previews.
  static final ValueNotifier<int?> activeAccount = ValueNotifier<int?>(null);
  static int _revision = 0;

  static int? get activeId => _activeId;
  static int get revision => _revision;

  static int requireAccountId() {
    final id = _activeId;
    if (id == null || id <= 0) {
      throw StateError('Account-scoped storage requires an active account');
    }
    return id;
  }

  static bool bind(int? accountId) {
    if (accountId != null && accountId <= 0) {
      throw ArgumentError.value(accountId, 'accountId');
    }
    if (_activeId == accountId) return false;
    _activeId = accountId;
    // Never carry previous-account network metadata or background counters.
    NebulaNetworkInspector.instance.setEnabled(false);
    NebulaBackgroundHealth.instance.reset();
    _revision++;
    activeAccount.value = accountId;
    return true;
  }
}
