import 'package:flutter/foundation.dart';

/// No sensitive packets or exception strings are persisted by default.
/// Compile-time opt-in is possible ONLY for debug builds used for local testing.
abstract final class PrivacyGuard {
  static const bool localDiagnostics =
      kDebugMode && bool.fromEnvironment('LIBENET_LOCAL_DIAGNOSTICS', defaultValue: false);

  /// Network/packet tracing must never be enabled by server-side instructions.
  static bool get enableWireLogging => localDiagnostics;
}
