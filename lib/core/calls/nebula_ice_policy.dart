/// Fail-closed relay-only policy for P2P WebRTC. This cannot affect the
/// MAX signaling service, SFU transport, or the user's VPN route.
abstract final class NebulaIcePolicy {
  static String mode(bool relayOnly) => relayOnly ? 'relay' : 'all';

  static bool containsTurn(Iterable<dynamic> servers) {
    for (final server in servers) {
      if (server is! Map) continue;
      final urls = server['urls'];
      final values = urls is Iterable ? urls : [urls];
      for (final url in values) {
        final value = url?.toString().toLowerCase() ?? '';
        if (value.startsWith('turn:') || value.startsWith('turns:')) {
          return true;
        }
      }
    }
    return false;
  }
}
