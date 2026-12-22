import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Adhan native service resolves Flutter assets and has robust cleanup',
    () {
      final source = File(
        'android/app/src/main/kotlin/com/aqim/app/AdhanAlarmService.kt',
      ).readAsStringSync();

      expect(source, contains('flutter_assets/assets/adhan/'));
      expect(source, contains('assets/adhan/'));
      expect(source, contains('setAudioAttributes'));
      expect(source, contains('USAGE_ALARM'));
      expect(source, contains('releasePlayer()'));
    },
  );

  test('Adhan native scheduler uses exact alarms when available', () {
    final source = File(
      'android/app/src/main/kotlin/com/aqim/app/AdhanAlarmScheduler.kt',
    ).readAsStringSync();

    expect(source, contains('canScheduleExactAlarms()'));
    expect(source, contains('setAlarmClock('));
    expect(source, contains('setAndAllowWhileIdle('));
  });

  test('boot restoration refreshes both local calendar dates', () {
    final source = File(
      'android/app/src/main/kotlin/com/aqim/app/AdhanAlarmScheduler.kt',
    ).readAsStringSync();
    final start = source.indexOf('fun requestReschedule');
    final end = source.indexOf('fun requestSystemTimeReschedule', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final method = source.substring(start, end);
    expect(method, contains('rescheduleStored(context)'));
    expect(method, contains('refreshCurrentAndTomorrowAsync(context)'));
  });

  test('system time refresh invalidates stale timezone alarms first', () {
    final source = File(
      'android/app/src/main/kotlin/com/aqim/app/AdhanAlarmScheduler.kt',
    ).readAsStringSync();
    final methodStart = source.indexOf('fun requestSystemTimeReschedule');
    final methodEnd = source.indexOf('fun scheduleMaintenance', methodStart);

    expect(methodStart, greaterThanOrEqualTo(0));
    expect(methodEnd, greaterThan(methodStart));
    final method = source.substring(methodStart, methodEnd);
    expect(method, contains('rescheduleStored(context)'));
    expect(
      method.indexOf('rescheduleStored(context)'),
      lessThan(method.indexOf('refreshCurrentAndTomorrowAsync(context)')),
    );
    expect(method, isNot(contains('cancelAllStoredAlarms(context)')));
  });

  test('exact alarm access is requested only from an explicit settings action', () {
    final notificationSource =
        File('lib/services/notification_service.dart').readAsStringSync();
    final scheduleStart =
        notificationSource.indexOf('  Future<void> scheduleAllForToday(');
    final scheduleEnd =
        notificationSource.indexOf('  Future<void> _scheduleTomorrowSafety(', scheduleStart);
    expect(scheduleStart, greaterThanOrEqualTo(0));
    expect(scheduleEnd, greaterThan(scheduleStart));
    final scheduleMethod =
        notificationSource.substring(scheduleStart, scheduleEnd);
    expect(scheduleMethod, contains('await refreshExactAlarmPermission();'));
    expect(scheduleMethod, isNot(contains('requestExactAlarmPermission()')));

    final settingsSource =
        File('lib/screens/settings_screen.dart').readAsStringSync();
    expect(settingsSource, contains('_requestExactAlarmAccess()'));
    expect(settingsSource, contains('requestExactAlarmPermission()'));
    expect(settingsSource, contains('loadPrayerTimes()'));
  });

  test('full-screen alarm access is checked and requested from Settings only', () {
    final activity = File(
      'android/app/src/main/kotlin/com/aqim/app/MainActivity.kt',
    ).readAsStringSync();
    final notificationSource =
        File('lib/services/notification_service.dart').readAsStringSync();
    final settingsSource =
        File('lib/screens/settings_screen.dart').readAsStringSync();

    expect(activity, contains('canUseFullScreenIntent'));
    expect(
      activity,
      contains('Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT'),
    );
    expect(
      notificationSource,
      contains("'canUseFullScreenIntent'"),
    );
    expect(
      notificationSource,
      contains("'requestFullScreenIntentPermission'"),
    );
    expect(settingsSource, contains('_refreshFullScreenIntentAccess()'));
    expect(settingsSource, contains('_requestFullScreenIntentAccess()'));
  });

  test('native pre-prayer alarms persist and restore after reboot', () {
    final scheduler = File(
      'android/app/src/main/kotlin/com/aqim/app/PrePrayerAlarmScheduler.kt',
    ).readAsStringSync();
    final activity = File(
      'android/app/src/main/kotlin/com/aqim/app/MainActivity.kt',
    ).readAsStringSync();
    final receiver = File(
      'android/app/src/main/kotlin/com/aqim/app/AdhanBootReceiver.kt',
    ).readAsStringSync();

    expect(scheduler, contains('aqim_native_pre_prayer_alarms'));
    expect(scheduler, contains('fun schedule('));
    expect(scheduler, contains('fun restoreAll('));
    expect(scheduler, contains('Calendar.getInstance()'));
    expect(scheduler, contains('record.getInt("year")'));
    expect(scheduler, contains('record.getInt("month")'));
    expect(scheduler, contains('record.getInt("day")'));
    expect(scheduler, contains('record.getInt("hour")'));
    expect(scheduler, contains('record.getInt("minute")'));
    expect(activity, contains('PrePrayerAlarmScheduler.schedule(this'));
    expect(activity, contains('PrePrayerAlarmScheduler.cancel(this, id)'));
    expect(receiver, contains('PrePrayerAlarmScheduler.restoreAll(context)'));
  });

  test('native scheduler falls back to offline Morocco timings', () {
    final source = File(
      'android/app/src/main/kotlin/com/aqim/app/AdhanAlarmScheduler.kt',
    ).readAsStringSync();

    expect(source, contains('private fun calculateOfflinePrayerTimings('));
    expect(
      source,
      contains('?: calculateOfflinePrayerTimings(calendar, lat, lng)'),
    );
    expect(source, contains('fetchApiTimings(url)'));
    expect(source, contains('hasCompletePrayerTimings'));
    expect(source, contains('getOffset(localNoon.timeInMillis)'));
    expect(source, contains('prayerHourAngle(19.0'));
    expect(source, contains('prayerHourAngle(17.0'));
    expect(source, contains('prayerHourAngle(0.833'));
  });

  test('refresh rejects incomplete API schedules before replacing alarms', () {
    final source = File(
      'android/app/src/main/kotlin/com/aqim/app/AdhanAlarmScheduler.kt',
    ).readAsStringSync();

    expect(source, contains('var validTimingCount = 0'));
    expect(source, contains('if (hour !in 0..23 || minute !in 0..59) continue'));
    expect(source, contains('validTimingCount++'));
    expect(source, contains('if (validTimingCount != MAX_PRAYERS) return'));
  });

  test('refresh replaces stale safety alarms and restores tomorrow alarms', () {
    final source = File(
      'android/app/src/main/kotlin/com/aqim/app/AdhanAlarmScheduler.kt',
    ).readAsStringSync();

    expect(source, contains('private fun storedAlarmIds'));
    expect(source, contains('for (id in storedAlarmIds(prefs))'));
    expect(source, contains('cancelAllStoredAlarms(context)'));
    expect(source, contains('savedSounds'));
    expect(source, contains('storedDate == currentDate || storedDate == tomorrowDate'));
  });

  test('today and tomorrow Adhan refreshes keep separate stored alarms', () {
    final source = File(
      'android/app/src/main/kotlin/com/aqim/app/AdhanAlarmScheduler.kt',
    ).readAsStringSync();
    final methodStart = source.indexOf('private fun refreshForDate');
    final methodEnd = source.indexOf('private data class AlarmData', methodStart);
    expect(methodStart, greaterThanOrEqualTo(0));
    expect(methodEnd, greaterThan(methodStart));

    final refresh = source.substring(methodStart, methodEnd);
    expect(source, contains('TOMORROW_ID_OFFSET = 10000'));
    expect(refresh, contains('val targetDate = dateString(calendar.timeInMillis)'));
    expect(refresh, contains('val isTomorrow = targetDate != todayDate'));
    expect(refresh, contains('if (isTomorrow) TOMORROW_ID_OFFSET + primaryId'));
    expect(refresh, contains('cancelStoredAlarmsForDate(context, targetDate)'));
    expect(
      refresh.indexOf('if (validTimingCount != MAX_PRAYERS) return'),
      lessThan(refresh.indexOf('cancelStoredAlarmsForDate(context, targetDate)')),
    );
    expect(refresh, isNot(contains('cancelAllStoredAlarms(context)')));
  });

  test('tomorrow prayer and Quran reminders clear stale IDs before rescheduling', () {
    final source = File('lib/services/notification_service.dart')
        .readAsStringSync();
    final start = source.indexOf('  Future<void> _scheduleTomorrowSafety(');
    final end = source.indexOf('  Future<void> _scheduleReligiousEvents()', start);

    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final method = source.substring(start, end);
    final compact = method.replaceAll(RegExp(r'\s+'), '');

    final nativePreCancel = compact.indexOf("invokeMethod('cancel',");
    final pluginPreCancel = compact.indexOf('_plugin.cancel(id:base)');
    final checkInCancel = compact.indexOf('_plugin.cancel(id:base+1)');
    final nativeAdhanCancel = compact.indexOf("invokeMethod('cancelAdhan',");
    final pluginAdhanCancel = compact.indexOf('_plugin.cancel(id:base+2)');

    expect(nativePreCancel, greaterThanOrEqualTo(0));
    expect(pluginPreCancel, greaterThanOrEqualTo(0));
    expect(checkInCancel, greaterThanOrEqualTo(0));
    expect(nativeAdhanCancel, greaterThanOrEqualTo(0));
    expect(pluginAdhanCancel, greaterThanOrEqualTo(0));
    expect(nativePreCancel, lessThan(compact.indexOf('if(prePrayerEnabled')));
    expect(pluginPreCancel, lessThan(compact.indexOf('if(prePrayerEnabled')));
    expect(checkInCancel, lessThan(compact.indexOf('if(!missedCheckInEnabled')));
    expect(nativeAdhanCancel, lessThan(compact.indexOf('if(adhanEnabled')));
    expect(pluginAdhanCancel, lessThan(compact.indexOf('if(adhanEnabled')));

    final quranCancel = compact.indexOf('_plugin.cancel(id:entry.key)');
    final quranGuard = compact.indexOf('if(scheduled==null');
    final witrCancel = compact.indexOf('_plugin.cancel(id:offset+_witrId)');
    final witrGuard = compact.indexOf('if(witr!=null');
    expect(quranCancel, greaterThanOrEqualTo(0));
    expect(quranGuard, greaterThan(quranCancel));
    expect(witrCancel, greaterThanOrEqualTo(0));
    expect(witrGuard, greaterThan(witrCancel));
  });

  test('native tomorrow Adhan IDs replace Flutter offline safety IDs', () {
    final native = File(
      'android/app/src/main/kotlin/com/aqim/app/AdhanAlarmScheduler.kt',
    ).readAsStringSync();
    final flutter = File('lib/services/notification_service.dart')
        .readAsStringSync();

    expect(native, contains('TOMORROW_ID_OFFSET = 10000'));
    expect(flutter, contains('const offset = 10000'));
    expect(flutter, contains('id: base + 2'));
  });

  test('unused raw Adhan duplicates are not packaged', () {
    const duplicateAdhanFiles = [
      'adhan.mp3',
      'azan_1.mp3',
      'azan_2.mp3',
      'azan_3.mp3',
      'azan_abdebast.mp3',
      'azan_maroc_1.mp3',
      'azan_maroc_2.mp3',
    ];
    for (final file in duplicateAdhanFiles) {
      expect(
        File('android/app/src/main/res/raw/$file').existsSync(),
        isFalse,
        reason: '$file is loaded through the Flutter Adhan assets instead.',
      );
    }
  });

  test('Android manifest declares media playback foreground services', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    expect(manifest, contains('FOREGROUND_SERVICE'));
    expect(manifest, contains('FOREGROUND_SERVICE_MEDIA_PLAYBACK'));
    expect(
      manifest,
      contains('android:foregroundServiceType="mediaPlayback"'),
    );
    expect(manifest, contains('.AdhanAlarmService'));
    expect(manifest, contains('.PrePrayerAlarmService'));
  });
}
