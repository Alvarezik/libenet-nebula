import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:libenet_nebula/core/config/libenet_settings.dart';
import 'package:libenet_nebula/core/privacy/nebula_deleted_archive.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Disabled by default; configurable retention remains bounded', () async {
    await LibeNetSettings.load();
    await NebulaDeletedArchive.load();
    expect(NebulaDeletedArchive.enabled, false);
    await NebulaDeletedArchive.setRetentionDays(10000);
    expect(NebulaDeletedArchive.retentionDays.value, 365);
    await NebulaDeletedArchive.setMaxEntries(1);
    expect(NebulaDeletedArchive.maxEntries.value, 50);
    await NebulaDeletedArchive.setMediaLimitMB(1000);
    expect(NebulaDeletedArchive.mediaLimitMB.value, 250);
    await NebulaDeletedArchive.setMediaLimitMB(0);
    expect(NebulaDeletedArchive.mediaLimitMB.value, 1);
    await LibeNetSettings.setViewDeleted(true);
    expect(NebulaDeletedArchive.enabled, true);
    await LibeNetSettings.setViewDeleted(false);
  });
}
