import 'package:aqim/models/prayer.dart';
import 'package:aqim/services/offline_prayer_times_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const latitude = 31.6295;
  const longitude = -7.9811;

  test('local-noon timezone offset shifts all prayer times consistently', () {
    final date = DateTime(2026, 3, 15);
    final gmtZero = OfflinePrayerTimesService.calculateForDate(
      date: date,
      latitude: latitude,
      longitude: longitude,
      timezoneOffsetOverride: Duration.zero,
    )!;
    final gmtPlusOne = OfflinePrayerTimesService.calculateForDate(
      date: date,
      latitude: latitude,
      longitude: longitude,
      timezoneOffsetOverride: const Duration(hours: 1),
    )!;

    for (final prayer in Prayer.values) {
      expect(
        gmtPlusOne[prayer]!.difference(gmtZero[prayer]!),
        const Duration(hours: 1),
        reason: 'Expected ${prayer.name} to use the requested local offset',
      );
      expect(gmtZero[prayer]!.year, date.year);
      expect(gmtZero[prayer]!.month, date.month);
      expect(gmtZero[prayer]!.day, date.day);
    }
  });

  test('default offset matches the requested date local-noon offset', () {
    final date = DateTime(2026, 3, 15);
    final localNoonOffset =
        DateTime(date.year, date.month, date.day, 12).timeZoneOffset;
    final implicit = OfflinePrayerTimesService.calculateForDate(
      date: date,
      latitude: latitude,
      longitude: longitude,
    )!;
    final explicit = OfflinePrayerTimesService.calculateForDate(
      date: date,
      latitude: latitude,
      longitude: longitude,
      timezoneOffsetOverride: localNoonOffset,
    )!;

    for (final prayer in Prayer.values) {
      expect(implicit[prayer], explicit[prayer]);
    }
  });
}
