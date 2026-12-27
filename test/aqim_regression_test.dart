import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aqim/models/prayer.dart';
import 'package:aqim/services/offline_prayer_times_service.dart';
import 'package:aqim/state/app_state.dart';
import 'package:aqim/state/app_state_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Aqim prayer regression', () {
    test('keeps the five daily prayers in canonical order', () {
      final state = AppState();

      expect(state.activePrayers, const [
        Prayer.fajr,
        Prayer.dhuhr,
        Prayer.asr,
        Prayer.maghrib,
        Prayer.isha,
      ]);
      expect(state.todayStatus.length, 5);
      expect(state.todayStatus.values, everyElement(PrayerStatus.pending));
    });

    test('missing location never displays placeholder prayer times', () {
      final state = AppState();

      expect(state.nextPrayer, isNull);
      expect(state.nextPrayerTime, isNull);
      expect(state.displayTimeFor(Prayer.fajr), '--:--');
    });

    test('offline prayer times return five ordered local times', () {
      final times = OfflinePrayerTimesService.calculateForDate(
        date: DateTime(2026, 9, 7),
        latitude: 30.4278,
        longitude: -9.5981,
      );

      expect(times, isNotNull);
      expect(times!.length, 5);
      final values = Prayer.values.map((prayer) => times[prayer]!).toList();
      for (var i = 1; i < values.length; i++) {
        expect(values[i].isAfter(values[i - 1]), isTrue,
            reason: 'Prayer times must remain chronological');
      }
    });

    test('completed prayer survives AppState persistence and reload', () async {
      SharedPreferences.setMockInitialValues({});
      final first = AppState();
      await first.init(loadPrayerTimesOnStartup: false);

      expect(first.todayStatus[Prayer.fajr], PrayerStatus.pending);
      await first.markDone(Prayer.fajr);
      expect(first.todayStatus[Prayer.fajr], PrayerStatus.done);

      final second = AppState();
      await second.init();
      expect(second.todayStatus[Prayer.fajr], PrayerStatus.done);
    });

    test('onboarding completion persists across AppState recreation', () async {
      SharedPreferences.setMockInitialValues({});
      final first = AppState();
      final restored = AppState();
      try {
        await first.init(loadPrayerTimesOnStartup: false);

        expect(first.onboardingComplete, isFalse);
        await first.completeOnboarding();

        expect(first.onboardingComplete, isTrue);
        expect(
          (await SharedPreferences.getInstance()).getBool('ob_complete'),
          isTrue,
        );

        await restored.init(loadPrayerTimesOnStartup: false);
        expect(restored.onboardingComplete, isTrue);
      } finally {
        // AppState.init starts a clock timer and a best-effort prayer refresh.
        first.dispose();
        restored.dispose();
      }
    });

    test('explicit notification grant triggers schedule recovery', () {
      final source = File('lib/screens/onboarding_screen.dart')
          .readAsStringSync();
      final start = source.indexOf(
        'Future<void> _requestNotifications(AppState state)',
      );
      final end = source.indexOf(
        'Future<void> _requestExactAlarm(AppState state)',
        start,
      );

      expect(start, greaterThanOrEqualTo(0));
      expect(end, greaterThan(start));
      final explicitGrant = source.substring(start, end);
      expect(explicitGrant, contains('requestNotificationsPermission()'));
      expect(explicitGrant, contains('if (granted)'));
      expect(explicitGrant, contains('recoverNotificationsAfterSettings()'));
    });

    test('prayer-time refresh never requests notification permission', () {
      final source = File('lib/state/app_state.dart').readAsStringSync();
      final start = source.indexOf('Future<void> loadPrayerTimes()');
      final end = source.indexOf('Future<void> refreshNotificationStatus()', start);

      expect(start, greaterThanOrEqualTo(0));
      expect(end, greaterThan(start));
      final refreshMethod = source.substring(start, end);
      expect(refreshMethod, isNot(contains('requestNotificationsPermission()')));
      expect(refreshMethod, contains('notificationsPermissionGranted'));
      expect(refreshMethod, contains('scheduleAllForToday'));
    });

    test('startup location refresh never requests permission implicitly', () {
      final source = File('lib/services/location_service.dart')
          .readAsStringSync();
      final start = source.indexOf('static Future<Position?> getCurrentPosition()');
      final end = source.indexOf('static Future<bool> openAppSettings()', start);

      expect(start, greaterThanOrEqualTo(0));
      expect(end, greaterThan(start));
      final startupMethod = source.substring(start, end);
      expect(startupMethod, isNot(contains('requestPermission()')));
      expect(startupMethod, contains('getLastKnownPosition()'));

      final explicitRequestStart =
          source.indexOf('static Future<bool> requestLocationPermission()');
      final explicitRequestEnd =
          source.indexOf('static Future<bool> hasLocationPermission()',
              explicitRequestStart);
      expect(explicitRequestStart, greaterThanOrEqualTo(0));
      expect(explicitRequestEnd, greaterThan(explicitRequestStart));
      expect(
        source.substring(explicitRequestStart, explicitRequestEnd),
        contains('requestPermission()'),
      );
    });
  });
}
