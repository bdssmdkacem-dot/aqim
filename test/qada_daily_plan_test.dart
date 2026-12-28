import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aqim/services/qada_daily_plan.dart';
import 'package:aqim/services/qada_prayer_tracker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('daily plan is disabled by default and can be persisted', () async {
    final preferences = await SharedPreferences.getInstance();
    final defaults = QadaDailyPlan.load(preferences);
    expect(defaults.enabled, isFalse);
    expect(defaults.targetPerDay, 1);

    final configured = defaults.copyWith(
      targetPerDay: 6,
      enabled: true,
    );
    await configured.save(preferences);
    final restored = QadaDailyPlan.load(preferences);

    expect(restored.enabled, isTrue);
    expect(restored.paused, isFalse);
    expect(restored.targetPerDay, 6);
  });

  test('qada reminder preferences persist and can be edited or disabled', () async {
    final preferences = await SharedPreferences.getInstance();
    final defaults = QadaDailyPlan.load(preferences);
    expect(defaults.reminderEnabled, isFalse);
    expect(defaults.reminderTimeLabel, '20:30');

    final configured = defaults.copyWith(
      enabled: true,
      reminderEnabled: true,
      reminderHour: 7,
      reminderMinute: 5,
    );
    await configured.save(preferences);
    final restored = QadaDailyPlan.load(preferences);
    expect(restored.reminderEnabled, isTrue);
    expect(restored.reminderHour, 7);
    expect(restored.reminderMinute, 5);
    expect(restored.reminderTimeLabel, '07:05');

    final disabled = restored.copyWith(reminderEnabled: false);
    await disabled.save(preferences);
    expect(QadaDailyPlan.load(preferences).reminderEnabled, isFalse);
  });

  test('invalid saved qada reminder time is safely clamped', () async {
    SharedPreferences.setMockInitialValues({
      '${QadaDailyPlan.storageKey}_reminder_hour': 99,
      '${QadaDailyPlan.storageKey}_reminder_minute': -8,
    });
    final plan = QadaDailyPlan.load(await SharedPreferences.getInstance());
    expect(plan.reminderHour, 23);
    expect(plan.reminderMinute, 0);
    expect(plan.reminderTimeLabel, '23:00');
  });

  test('daily progress counts only qada events from the local calendar day', () async {
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);
    final now = DateTime(2026, 12, 17, 18);
    await tracker.setRemaining(QadaPrayer.fajr, 13);
    await tracker.markCompleted(
      QadaPrayer.fajr,
      completedAt: DateTime(2026, 12, 17, 7),
    );
    await tracker.markCompleted(
      QadaPrayer.fajr,
      completedAt: DateTime(2026, 12, 17, 13),
    );
    await tracker.markCompleted(
      QadaPrayer.fajr,
      completedAt: DateTime(2026, 12, 16, 16),
    );

    final plan = const QadaDailyPlan(
      targetPerDay: 4,
      enabled: true,
    );
    final snapshot = tracker.load();
    expect(plan.completedToday(snapshot, now: now), 2);
    expect(plan.remainingToday(snapshot, now: now), 2);
    expect(plan.estimatedDays(snapshot), 3);
  });

  test("pause removes today's pressure and hides the completion estimate", () async {
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);
    await tracker.setRemaining(QadaPrayer.isha, 20);
    final snapshot = tracker.load();
    final paused = const QadaDailyPlan(
      targetPerDay: 5,
      enabled: true,
      paused: true,
    );

    expect(paused.remainingToday(snapshot), 0);
    expect(paused.estimatedDays(snapshot), isNull);
  });

  test('estimate is zero when no qada remains and null before plan activation', () async {
    final empty = QadaSnapshot.empty();
    expect(const QadaDailyPlan().estimatedDays(empty), 0);

    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);
    await tracker.setRemaining(QadaPrayer.fajr, 8);
    expect(
      const QadaDailyPlan(targetPerDay: 2).estimatedDays(tracker.load()),
      isNull,
    );
  });

  test('daily target is clamped when loading corrupted preferences', () async {
    SharedPreferences.setMockInitialValues({
      '${QadaDailyPlan.storageKey}_target': 10000,
      '${QadaDailyPlan.storageKey}_enabled': true,
    });
    final plan = QadaDailyPlan.load(await SharedPreferences.getInstance());
    expect(plan.targetPerDay, QadaDailyPlan.maximumTarget);
  });
  test('does not ask for more qada today than the outstanding balance', () async {
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);
    await tracker.setRemaining(QadaPrayer.fajr, 2);
    final plan = const QadaDailyPlan(targetPerDay: 10, enabled: true);

    expect(plan.remainingToday(tracker.load()), 2);
  });

  test('changing or pausing a daily target never changes saved qada balances or history', () async {
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);
    await tracker.setRemaining(QadaPrayer.fajr, 8);
    await tracker.markCompleted(
      QadaPrayer.fajr,
      completedAt: DateTime.utc(2026, 12, 20, 7),
    );
    final before = tracker.load();

    final originalPlan = QadaDailyPlan.load(preferences).copyWith(
      enabled: true,
      targetPerDay: 2,
    );
    await originalPlan.save(preferences);
    final changedPlan = QadaDailyPlan.load(preferences).copyWith(
      targetPerDay: 5,
    );
    await changedPlan.save(preferences);
    final pausedPlan = QadaDailyPlan.load(preferences).copyWith(
      paused: true,
    );
    await pausedPlan.save(preferences);

    final after = tracker.load();
    expect(after.prayers[QadaPrayer.fajr]!.total,
        before.prayers[QadaPrayer.fajr]!.total);
    expect(after.prayers[QadaPrayer.fajr]!.completed,
        before.prayers[QadaPrayer.fajr]!.completed);
    expect(after.prayers[QadaPrayer.fajr]!.remaining,
        before.prayers[QadaPrayer.fajr]!.remaining);
    expect(after.events, before.events);
    expect(QadaDailyPlan.load(preferences).targetPerDay, 5);
    expect(QadaDailyPlan.load(preferences).paused, isTrue);
  });

}
