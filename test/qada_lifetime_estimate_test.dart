import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aqim/services/qada_lifetime_estimate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('counts both selected calendar dates, including leap day', () {
    final estimate = QadaLifetimeEstimate(
      startDate: DateTime(2024, 2, 28, 22),
      endDate: DateTime(2024, 3, 1, 2),
    );
    expect(estimate.elapsedDays, 3);
    expect(estimate.estimatedPerPrayer, 3);
    expect(estimate.balances.length, 5);
    expect(estimate.balances.values, everyElement(3));
  });

  test('subtracts only user-entered excluded days', () {
    final estimate = QadaLifetimeEstimate(
      startDate: DateTime(2026, 1, 1),
      endDate: DateTime(2026, 1, 10),
      excludedDays: 2,
    );
    expect(estimate.elapsedDays, 10);
    expect(estimate.estimatedPerPrayer, 8);
  });

  test('rejects a start date after the estimate end date', () {
    final estimate = QadaLifetimeEstimate(
      startDate: DateTime(2026, 1, 2),
      endDate: DateTime(2026, 1, 1),
    );
    expect(() => estimate.elapsedDays, throwsArgumentError);
  });

  test('rejects excluded days outside the elapsed calendar range', () {
    final estimate = QadaLifetimeEstimate(
      startDate: DateTime(2026, 1, 1),
      endDate: DateTime(2026, 1, 3),
      excludedDays: 4,
    );
    expect(() => estimate.estimatedPerPrayer, throwsArgumentError);
  });

  test('persists the chosen estimate inputs in one versioned value', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final estimate = QadaLifetimeEstimate(
      startDate: DateTime(2010, 5, 6),
      endDate: DateTime(2026, 5, 6),
      excludedDays: 30,
    );
    await estimate.save(preferences);

    expect(preferences.getString(QadaLifetimeEstimate.storageKeyV2), isNotNull);
    expect(preferences.getString(QadaLifetimeEstimate.startDateKey), isNull);
    expect(preferences.getInt(QadaLifetimeEstimate.excludedDaysKey), isNull);
    final restored = QadaLifetimeEstimate.load(
      preferences,
      endDate: DateTime(2026, 5, 7),
    );
    expect(restored?.startDate, DateTime(2010, 5, 6));
    expect(restored?.excludedDays, 30);
    expect(restored?.estimatedPerPrayer, estimate.estimatedPerPrayer + 1);
  });

  test('reads legacy estimate inputs and migrates them on the next save', () async {
    SharedPreferences.setMockInitialValues({
      QadaLifetimeEstimate.startDateKey: '2012-04-03',
      QadaLifetimeEstimate.excludedDaysKey: 12,
    });
    final preferences = await SharedPreferences.getInstance();
    final legacy = QadaLifetimeEstimate.load(
      preferences,
      endDate: DateTime(2026, 4, 3),
    );
    expect(legacy?.startDate, DateTime(2012, 4, 3));
    expect(legacy?.excludedDays, 12);

    await legacy!.save(preferences);
    expect(preferences.getString(QadaLifetimeEstimate.storageKeyV2), isNotNull);
    expect(preferences.getString(QadaLifetimeEstimate.startDateKey), isNull);
    expect(preferences.getInt(QadaLifetimeEstimate.excludedDaysKey), isNull);
    final restored = QadaLifetimeEstimate.load(
      preferences,
      endDate: DateTime(2026, 4, 3),
    );
    expect(restored?.startDate, DateTime(2012, 4, 3));
    expect(restored?.excludedDays, 12);
  });

  test('rejects a future start date in saved estimate data', () async {
    const saved = '{"version":2,"startDate":"2027-01-01","excludedDays":0}';
    SharedPreferences.setMockInitialValues({
      QadaLifetimeEstimate.storageKeyV2: saved,
    });
    final preferences = await SharedPreferences.getInstance();
    expect(
      () => QadaLifetimeEstimate.load(
        preferences,
        endDate: DateTime(2026, 12, 29),
      ),
      throwsFormatException,
    );
    expect(preferences.getString(QadaLifetimeEstimate.storageKeyV2), saved);
  });

  test('rejects saved excluded days beyond the elapsed range', () async {
    const saved = '{"version":2,"startDate":"2026-12-28","excludedDays":3}';
    SharedPreferences.setMockInitialValues({
      QadaLifetimeEstimate.storageKeyV2: saved,
    });
    final preferences = await SharedPreferences.getInstance();
    expect(
      () => QadaLifetimeEstimate.load(
        preferences,
        endDate: DateTime(2026, 12, 29),
      ),
      throwsFormatException,
    );
    expect(preferences.getString(QadaLifetimeEstimate.storageKeyV2), saved);
  });

  test('rejects impossible calendar dates in saved estimate data', () async {
    const saved = '{"version":2,"startDate":"2026-02-30","excludedDays":0}';
    SharedPreferences.setMockInitialValues({
      QadaLifetimeEstimate.storageKeyV2: saved,
    });
    final preferences = await SharedPreferences.getInstance();
    expect(
      () => QadaLifetimeEstimate.load(
        preferences,
        endDate: DateTime(2026, 12, 29),
      ),
      throwsFormatException,
    );
    expect(preferences.getString(QadaLifetimeEstimate.storageKeyV2), saved);
  });

  test('rejects saved dates outside the date picker supported range', () async {
    const saved = '{"version":2,"startDate":"1800-01-01","excludedDays":0}';
    SharedPreferences.setMockInitialValues({
      QadaLifetimeEstimate.storageKeyV2: saved,
    });
    final preferences = await SharedPreferences.getInstance();
    expect(
      () => QadaLifetimeEstimate.load(
        preferences,
        endDate: DateTime(2026, 12, 29),
      ),
      throwsFormatException,
    );
    expect(preferences.getString(QadaLifetimeEstimate.storageKeyV2), saved);
  });

  test('rejects impossible calendar dates in saved estimate data', () async {
    const saved = '{"version":2,"startDate":"2026-02-30","excludedDays":0}';
    SharedPreferences.setMockInitialValues({
      QadaLifetimeEstimate.storageKeyV2: saved,
    });
    final preferences = await SharedPreferences.getInstance();
    expect(
      () => QadaLifetimeEstimate.load(
        preferences,
        endDate: DateTime(2026, 12, 29),
      ),
      throwsFormatException,
    );
    expect(preferences.getString(QadaLifetimeEstimate.storageKeyV2), saved);
  });

  test('rejects saved dates outside the date picker supported range', () async {
    const saved = '{"version":2,"startDate":"1800-01-01","excludedDays":0}';
    SharedPreferences.setMockInitialValues({
      QadaLifetimeEstimate.storageKeyV2: saved,
    });
    final preferences = await SharedPreferences.getInstance();
    expect(
      () => QadaLifetimeEstimate.load(
        preferences,
        endDate: DateTime(2026, 12, 29),
      ),
      throwsFormatException,
    );
    expect(preferences.getString(QadaLifetimeEstimate.storageKeyV2), saved);
  });

  test('rejects malformed versioned estimate data without overwriting it', () async {
    const malformed = '{"version":2,"startDate":';
    SharedPreferences.setMockInitialValues({
      QadaLifetimeEstimate.storageKeyV2: malformed,
    });
    final preferences = await SharedPreferences.getInstance();
    expect(
      () => QadaLifetimeEstimate.load(
        preferences,
        endDate: DateTime(2026, 4, 3),
      ),
      throwsFormatException,
    );
    expect(
      preferences.getString(QadaLifetimeEstimate.storageKeyV2),
      malformed,
    );
  });
}
