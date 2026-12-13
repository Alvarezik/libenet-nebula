import 'dart:io';

/// Avoid turning server-supplied media URLs into requests to local services.
/// This is a conservative filter, not protection against DNS rebinding.
abstract final class NebulaMediaUrlPolicy {
  static bool allows(Uri uri) {
    if (uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return false;
    }
    final host = uri.host.toLowerCase();
    if (host == 'localhost' || host.endsWith('.localhost') ||
        host.endsWith('.local') || host.endsWith('.internal')) {
      return false;
    }
    // Host IP literals are disallowed, even if the device has a trusted TLS
    // certificate for one. Canonical CDN domain names are expected instead.
    final normalized = host.replaceAll('[', '').replaceAll(']', '');
    if (InternetAddress.tryParse(normalized) != null) return false;
    return true;
  }
}
