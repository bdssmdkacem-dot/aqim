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

  test('tomorrow pre-prayer alarms are cleared before applying preferences', () {
    final source = File('lib/services/notification_service.dart')
        .readAsStringSync();
    final start = source.indexOf('  Future<void> _scheduleTomorrowSafety(');
    final end = source.indexOf('  Future<void> _scheduleReligiousEvents()', start);

    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final method = source.substring(start, end);
    final nativeCancel = method.indexOf("invokeMethod('cancel'");
    final pluginCancel = method.indexOf('_plugin.cancel(id: base)');
    final checkInCancel = method.indexOf('_plugin.cancel(id: base + 1)');
    final nativeAdhanCancel = method.indexOf("invokeMethod(\n        'cancelAdhan'");
    final pluginAdhanCancel = method.indexOf('_plugin.cancel(id: base + 2)');
    final schedulingGuard = method.indexOf('if (prePrayerEnabled');
    final adhanGuard = method.indexOf('if (adhanEnabled');
    final checkInGuard = method.indexOf('if (!missedCheckInEnabled');

    for (final cancellation in [
      nativeCancel,
      pluginCancel,
      checkInCancel,
      nativeAdhanCancel,
      pluginAdhanCancel,
    ]) {
      expect(cancellation, greaterThanOrEqualTo(0));
    }
    expect(nativeCancel, lessThan(schedulingGuard));
    expect(pluginCancel, lessThan(schedulingGuard));
    expect(checkInCancel, lessThan(checkInGuard));
    expect(nativeAdhanCancel, lessThan(adhanGuard));
    expect(pluginAdhanCancel, lessThan(adhanGuard));

    final quranCancel = RegExp(
      r'_plugin\\.cancel\\(\\s*id:\\s*entry\\.key\\s*\\)',
    ).firstMatch(method);
    final quranScheduleGuard = method.indexOf('if (scheduled == null');
    final witrCancel = RegExp(
      r'_plugin\\.cancel\\(\\s*id:\\s*offset\\s*\\+\\s*_witrId\\s*\\)',
    ).firstMatch(method);
    final witrGuard = method.indexOf('if (witr != null');
    expect(quranCancel, isNotNull);
    expect(quranScheduleGuard, greaterThanOrEqualTo(0));
    expect(quranCancel!.start, lessThan(quranScheduleGuard));
    expect(witrCancel, isNotNull);
    expect(witrGuard, greaterThanOrEqualTo(0));
    expect(witrCancel!.start, lessThan(witrGuard));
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
