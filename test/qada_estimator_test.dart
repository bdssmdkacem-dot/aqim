import 'package:aqim/services/qada_estimator.dart';
import 'package:aqim/services/qada_prayer_tracker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('estimates each prayer from its own weekly missed average', () {
    final profile = QadaEstimateProfile(
      pubertyDate: DateTime(2024, 1, 1),
      periods: [
        QadaEstimatePeriod(
          start: DateTime(2024, 1, 1),
          end: DateTime(2024, 1, 7),
          missedPerWeek: {
            QadaPrayer.fajr: 7,
            QadaPrayer.dhuhr: 3,
            QadaPrayer.asr: 0,
            QadaPrayer.maghrib: 1,
            QadaPrayer.isha: 7,
          },
        ),
      ],
    );

    final result = profile.calculate(through: DateTime(2024, 1, 7));
    expect(result[QadaPrayer.fajr], 7);
    expect(result[QadaPrayer.dhuhr], 3);
    expect(result[QadaPrayer.asr], 0);
    expect(result[QadaPrayer.maghrib], 1);
    expect(result[QadaPrayer.isha], 7);
  });

  test('rounds only after summing adjacent estimate periods', () {
    final profile = QadaEstimateProfile(
      pubertyDate: DateTime(2024, 1, 1),
      periods: [
        for (var day = 1; day <= 7; day++)
          QadaEstimatePeriod(
            start: DateTime(2024, 1, day),
            end: DateTime(2024, 1, day),
            missedPerWeek: {QadaPrayer.fajr: 1},
          ),
      ],
    );

    expect(
      profile.calculate(through: DateTime(2024, 1, 7))[QadaPrayer.fajr],
      1,
    );
  });

  test('exempt days are excluded from countable days', () {
    final period = QadaEstimatePeriod(
      start: DateTime(2024, 1, 1),
      end: DateTime(2024, 1, 7),
      exemptDays: 2,
      missedPerWeek: {for (final p in QadaPrayer.values) p: 7},
    );

    expect(period.estimate().values, everyElement(5));
  });

  test('rejects overlapping estimate periods', () {
    final profile = QadaEstimateProfile(
      pubertyDate: DateTime(2024, 1, 1),
      periods: [
        QadaEstimatePeriod(
          start: DateTime(2024, 1, 1),
          end: DateTime(2024, 1, 5),
          missedPerWeek: const {},
        ),
        QadaEstimatePeriod(
          start: DateTime(2024, 1, 5),
          end: DateTime(2024, 1, 7),
          missedPerWeek: const {},
        ),
      ],
    );

    expect(
      () => profile.calculate(through: DateTime(2024, 1, 7)),
      throwsStateError,
    );
  });

  test('batch balance application preserves completed progress', () async {
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);
    await tracker.setRemaining(QadaPrayer.fajr, 4);
    await tracker.markCompleted(QadaPrayer.fajr);

    final updated = await tracker.setRemainingBalances({
      QadaPrayer.fajr: 12,
      QadaPrayer.dhuhr: 8,
      QadaPrayer.asr: 6,
      QadaPrayer.maghrib: 4,
      QadaPrayer.isha: 2,
    });

    expect(updated.prayers[QadaPrayer.fajr]!.completed, 1);
    expect(updated.prayers[QadaPrayer.fajr]!.remaining, 12);
    expect(updated.prayers[QadaPrayer.isha]!.remaining, 2);
    expect(updated.events, hasLength(1));
  });

  test('profile persists locally and restores dates and period rates', () async {
    final preferences = await SharedPreferences.getInstance();
    final profile = QadaEstimateProfile(
      pubertyDate: DateTime(2010, 5, 3),
      obligationDate: DateTime(2011, 2, 1),
      previouslyCompleted: {QadaPrayer.fajr: 11},
      periods: [
        QadaEstimatePeriod(
          start: DateTime(2011, 2, 1),
          end: DateTime(2011, 2, 7),
          exemptDays: 1,
          missedPerWeek: {QadaPrayer.fajr: 4},
        ),
      ],
    );

    await profile.save(preferences);
    final restored = QadaEstimateProfile.load(preferences);

    expect(restored, isNotNull);
    expect(restored!.pubertyDate, DateTime(2010, 5, 3));
    expect(restored.obligationDate, DateTime(2011, 2, 1));
    expect(restored.periods.single.exemptDays, 1);
    expect(restored.periods.single.missedPerWeek[QadaPrayer.fajr], 4);
    expect(restored.previouslyCompleted[QadaPrayer.fajr], 11);
  });
}
