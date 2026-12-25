import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android exposes reliable exact-alarm and app notification settings', () {
    final native = File(
      'android/app/src/main/kotlin/com/aqim/app/MainActivity.kt',
    ).readAsStringSync();

    expect(native, contains('canScheduleExactAlarms'));
    expect(native, contains('AlarmManager.ACTION_REQUEST_SCHEDULE_EXACT_ALARM'));
    expect(native, contains('Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM'));
    expect(native, contains('Settings.ACTION_APP_NOTIFICATION_SETTINGS'));
    expect(native, contains('Settings.ACTION_APPLICATION_DETAILS_SETTINGS'));
  });

  test('Dart uses native exact-alarm settings instead of plugin request helper', () {
    final service =
        File('lib/services/notification_service.dart').readAsStringSync();

    expect(service, contains("'canScheduleExactAlarms'"));
    expect(service, contains("'requestExactAlarmPermission'"));
    expect(service, contains("'openAppNotificationSettings'"));
    expect(service, isNot(contains('android.requestExactAlarmsPermission()')));
  });

  test('returning from Android settings rebuilds prayer schedules', () {
    final settings =
        File('lib/screens/settings_screen.dart').readAsStringSync();
    final state = File('lib/state/app_state.dart').readAsStringSync();

    expect(settings, contains('recoverNotificationsAfterSettings()'));
    expect(state, contains('Future<void> recoverNotificationsAfterSettings()'));
    expect(state, contains('scheduleAllForToday('));
    expect(state, contains('scheduleWeeklySummary('));
    expect(
      state,
      contains('if (!enabled)'),
      reason: 'A denied permission must not trigger another runtime prompt.',
    );
  });

  test('settings shows a direct action to enable app notifications', () {
    final settings =
        File('lib/screens/settings_screen.dart').readAsStringSync();

    expect(settings, contains('onOpenNotificationSettings'));
    expect(settings, contains('openAppNotificationSettings()'));
    expect(settings, contains('إعدادات إشعارات أقم'));
  });
}
