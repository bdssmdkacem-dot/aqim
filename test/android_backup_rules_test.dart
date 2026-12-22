import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android backup includes Aqim preferences and excludes media/cache', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final legacy = File(
      'android/app/src/main/res/xml/backup_rules.xml',
    ).readAsStringSync();
    final modern = File(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    ).readAsStringSync();

    expect(manifest, contains('android:allowBackup="true"'));
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
    expect(legacy, contains('domain="sharedpref"'));
    expect(legacy, contains('path="FlutterSharedPreferences.xml"'));
    expect(modern, contains('<cloud-backup>'));
    expect(modern, contains('<device-transfer>'));
    expect(modern, contains('path="FlutterSharedPreferences.xml"'));
    expect(legacy, isNot(contains('domain="file"')));
    expect(modern, isNot(contains('domain="file"')));
  });
}
