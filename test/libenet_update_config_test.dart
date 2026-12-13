import 'package:flutter_test/flutter_test.dart';
import 'package:libenet_nebula/core/utils/update_checker.dart';

void main() {
  test('unconfigured fork does not inspect upstream releases', () async {
    // This uses the default, unset dart-define values in the test process.
    if (UpdateChecker.configured) return;
    expect(await UpdateChecker.fetchLatest(), isNull);
    expect((await UpdateChecker.checkNow()).status, UpdateCheckStatus.failed);
  });
}
