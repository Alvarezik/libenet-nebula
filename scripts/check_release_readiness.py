#!/usr/bin/env python3
"""Guard invariants needed for a privacy-preserving source release.

This is not a Dart analyzer or a runtime network audit.
"""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1]

def check(path: str, *snippets: str):
    value = (root / path).read_text()
    missing = [snippet for snippet in snippets if snippet not in value]
    if missing:
        raise AssertionError(f'{path}: missing required markers: {missing}')
    print('PASS:', path)

check('lib/core/storage/account_data_scope.dart', 'requireAccountId()', 'static int get revision')
check('lib/core/storage/token_storage.dart', 'AccountDataScope.bind(accountId)', 'AccountDataScope.bind(null)', 'DownloadHistory.onAccountChanged()')
check('lib/core/utils/media_cache.dart', "'account_$accountId'", '_validUrl', 'NebulaMediaUrlPolicy.allows(uri)', 'purgeAccount(int accountId)', '_epochs[accountId]', 'getApplicationCacheDirectory()')
check('lib/core/privacy/media_url_policy.dart', "uri.scheme != 'https'", 'InternetAddress.tryParse')
check('lib/core/utils/download_history.dart', 'recent_downloads_v2', 'FlutterSecureStorage', 'persistentStorageAvailable', 'purgeAccount(int accountId)')
check('lib/core/crypto/message_decryption_cache.dart', 'AccountDataScope.requireAccountId()', 'revision != AccountDataScope.revision')
check('lib/core/crypto/encrypted_photo_cache.dart', 'AccountDataScope.requireAccountId()', 'accountRevision != AccountDataScope.revision')
check('lib/core/crypto/encrypted_photo.dart', 'MediaCache.fileForAccount(')
check('lib/main.dart', 'DownloadHistory.purgeLegacyMetadata()', 'MediaCache.ensureScopedCache()')
check('test/nebula_memory_isolation_test.dart', 'crosses account boundaries', 'selected account')
check('lib/core/storage/app_database.dart', 'databaseFactory = databaseFactorySqflitePlugin', 'databaseFactory = databaseFactoryFfi')
check('lib/backend/modules/account.dart', 'MediaCache.purgeAccount(accountId)', 'DownloadHistory.purgeAccount(accountId)')
check('android/app/build.gradle.kts', 'Release signing requires android/key.properties', 'signingConfigs.getByName("release")')
check('scripts/prepare_native.sh', 'f487eff2f8086b84ae1c7faa0418abec909e874b')
check('test/nebula_account_media_isolation_test.dart', 'cross account', 'account boundaries', 'unknown identity')

s = (root / 'android/app/build.gradle.kts').read_text()
assert 'signingConfigs.getByName("debug")' not in s, 'Release builds must not use the debug key'
print('PASS: release signing never falls back to a debug key')
