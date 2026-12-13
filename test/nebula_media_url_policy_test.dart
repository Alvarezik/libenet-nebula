import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/privacy/media_url_policy.dart';

void main() {
  test('media URLs are HTTPS only and never local IPs or hostnames', () {
    expect(NebulaMediaUrlPolicy.allows(Uri.parse('https://cdn.example.com/image.png')), isTrue);
    expect(NebulaMediaUrlPolicy.allows(Uri.parse('http://cdn.example.com/image.png')), isFalse);
    expect(NebulaMediaUrlPolicy.allows(Uri.parse('https://127.0.0.1/private')), isFalse);
    expect(NebulaMediaUrlPolicy.allows(Uri.parse('https://[::1]/private')), isFalse);
    expect(NebulaMediaUrlPolicy.allows(Uri.parse('https://files.local/private')), isFalse);
    expect(NebulaMediaUrlPolicy.allows(Uri.parse('https://user:pass@cdn.example.com/a')), isFalse);
  });
}
