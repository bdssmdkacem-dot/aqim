import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aqim/services/qada_prayer_tracker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences preferences;
  late QadaPrayerTracker tracker;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    tracker = QadaPrayerTracker(preferences);
  });

  test('starts with zero counts for all five obligatory prayers', () {
    final snapshot = tracker.load();
    expect(snapshot.prayers.length, 5);
    expect(snapshot.total, 0);
    expect(snapshot.remaining, 0);
    expect(snapshot.completed, 0);
  });

  test('stores totals independently for each prayer', () async {
    await tracker.setTotal(QadaPrayer.fajr, 12);
    await tracker.setTotal(QadaPrayer.asr, 7);
    final snapshot = tracker.load();
    expect(snapshot.prayers[QadaPrayer.fajr]!.remaining, 12);
    expect(snapshot.prayers[QadaPrayer.asr]!.remaining, 7);
    expect(snapshot.prayers[QadaPrayer.dhuhr]!.total, 0);
  });

  test('sets the lifetime outstanding balance without erasing prior qada', () async {
    await tracker.setTotal(QadaPrayer.fajr, 10);
    await tracker.markCompleted(QadaPrayer.fajr);
    await tracker.markCompleted(QadaPrayer.fajr);

    final updated = await tracker.setRemaining(QadaPrayer.fajr, 7);
    final progress = updated.prayers[QadaPrayer.fajr]!;

    expect(progress.completed, 2);
    expect(progress.remaining, 7);
    expect(progress.total, 9);
    expect(updated.events, hasLength(2));
  });

  test('allows setting the lifetime outstanding balance to zero', () async {
    await tracker.setTotal(QadaPrayer.isha, 4);
    await tracker.markCompleted(QadaPrayer.isha);
    final updated = await tracker.setRemaining(QadaPrayer.isha, 0);

    expect(updated.prayers[QadaPrayer.isha]!.completed, 1);
    expect(updated.prayers[QadaPrayer.isha]!.remaining, 0);
    expect(updated.prayers[QadaPrayer.isha]!.total, 1);
  });

  test('a confirmed missed prayer enters the lifetime balance only once', () async {
    final missedAt = DateTime.now();
    await tracker.recordMissed(QadaPrayer.asr, missedAt: missedAt);
    await tracker.recordMissed(QadaPrayer.asr, missedAt: missedAt);

    final progress = tracker.load().prayers[QadaPrayer.asr]!;
    expect(progress.total, 1);
    expect(progress.completed, 0);
    expect(progress.remaining, 1);
  });

  test('a recorded missed prayer can be completed once and safely undone', () async {
    final missedAt = DateTime.now();
    await tracker.recordMissed(QadaPrayer.maghrib, missedAt: missedAt);

    final completed = await tracker.completeRecordedMissed(
      QadaPrayer.maghrib,
      missedAt: missedAt,
      completedAt: missedAt,
    );
    expect(completed.prayers[QadaPrayer.maghrib]!.remaining, 0);
    expect(completed.prayers[QadaPrayer.maghrib]!.completed, 1);

    final duplicate = await tracker.completeRecordedMissed(
      QadaPrayer.maghrib,
      missedAt: missedAt,
      completedAt: missedAt,
    );
    expect(duplicate.prayers[QadaPrayer.maghrib]!.completed, 1);

    final undone = await tracker.undoLast(QadaPrayer.maghrib);
    expect(undone.prayers[QadaPrayer.maghrib]!.remaining, 1);

    final completedAgain = await tracker.completeRecordedMissed(
      QadaPrayer.maghrib,
      missedAt: missedAt,
      completedAt: missedAt,
    );
    expect(completedAgain.prayers[QadaPrayer.maghrib]!.remaining, 0);
    expect(completedAgain.prayers[QadaPrayer.maghrib]!.completed, 1);
  });

  test('undoing an unrelated same-day qada event preserves missed-entry idempotency', () async {
    final missedAt = DateTime.now();
    await tracker.recordMissed(QadaPrayer.asr, missedAt: missedAt);
    await tracker.completeRecordedMissed(
      QadaPrayer.asr,
      missedAt: missedAt,
      completedAt: missedAt,
    );
    await tracker.setRemaining(QadaPrayer.asr, 1);
    await tracker.markCompleted(QadaPrayer.asr, completedAt: missedAt);

    await tracker.undoLast(QadaPrayer.asr);
    final afterManualUndo = await tracker.completeRecordedMissed(
      QadaPrayer.asr,
      missedAt: missedAt,
      completedAt: missedAt,
    );
    expect(afterManualUndo.prayers[QadaPrayer.asr]!.completed, 1);

    await tracker.undoLast(QadaPrayer.asr);
    final afterMissedUndo = await tracker.completeRecordedMissed(
      QadaPrayer.asr,
      missedAt: missedAt,
      completedAt: missedAt,
    );
    expect(afterMissedUndo.prayers[QadaPrayer.asr]!.completed, 1);
  });

  test('records completion, reduces remaining and persists history', () async {
    await tracker.setTotal(QadaPrayer.dhuhr, 3);
    final timestamp = DateTime.utc(2026, 12, 16, 12);
    final updated = await tracker.markCompleted(QadaPrayer.dhuhr, completedAt: timestamp);
    expect(updated.prayers[QadaPrayer.dhuhr]!.completed, 1);
    expect(updated.prayers[QadaPrayer.dhuhr]!.remaining, 2);
    expect(updated.events.single.completedAt, timestamp);
    expect(tracker.load().completed, 1);
  });

  test('prevents completing more than the recorded total', () async {
    await tracker.setTotal(QadaPrayer.maghrib, 1);
    await tracker.markCompleted(QadaPrayer.maghrib);
    await expectLater(tracker.markCompleted(QadaPrayer.maghrib), throwsA(isA<StateError>()));
    expect(tracker.load().prayers[QadaPrayer.maghrib]!.remaining, 0);
  });

  test('does not allow reducing total below completed count', () async {
    await tracker.setTotal(QadaPrayer.isha, 2);
    await tracker.markCompleted(QadaPrayer.isha);
    await expectLater(tracker.setTotal(QadaPrayer.isha, 0), throwsA(isA<StateError>()));
    expect(tracker.load().prayers[QadaPrayer.isha]!.completed, 1);
  });

  test('undo removes the latest matching event and restores remaining', () async {
    await tracker.setTotal(QadaPrayer.fajr, 2);
    await tracker.markCompleted(QadaPrayer.fajr, completedAt: DateTime.utc(2026, 12, 16, 7));
    await tracker.markCompleted(QadaPrayer.fajr, completedAt: DateTime.utc(2026, 12, 16, 8));
    final updated = await tracker.undoLast(QadaPrayer.fajr);
    expect(updated.prayers[QadaPrayer.fajr]!.completed, 1);
    expect(updated.prayers[QadaPrayer.fajr]!.remaining, 1);
    expect(updated.events, hasLength(1));
    expect(updated.events.single.completedAt, DateTime.utc(2026, 12, 16, 7));
  });

  test('rejects corrupt legacy state instead of silently erasing the balance', () async {
    await preferences.setString(QadaPrayerTracker.storageKey, '{broken');
    expect(() => tracker.load(), throwsFormatException);
    expect(preferences.getString(QadaPrayerTracker.storageKey), '{broken');
  });
  test('restores saved balances and history through a fresh tracker instance', () async {
    await tracker.setTotal(QadaPrayer.fajr, 5);
    await tracker.markCompleted(
      QadaPrayer.fajr,
      completedAt: DateTime.utc(2026, 12, 17, 6),
    );

    final restored = QadaPrayerTracker(
      await SharedPreferences.getInstance(),
    ).load();

    expect(restored.prayers[QadaPrayer.fajr]!.total, 5);
    expect(restored.prayers[QadaPrayer.fajr]!.completed, 1);
    expect(restored.prayers[QadaPrayer.fajr]!.remaining, 4);
    expect(restored.events, hasLength(1));
  });

  test('updates all five estimated balances atomically and preserves completed history', () async {
    await tracker.setRemaining(QadaPrayer.fajr, 9);
    await tracker.markCompleted(
      QadaPrayer.fajr,
      completedAt: DateTime.utc(2026, 12, 1),
    );

    final updated = await tracker.setRemainingForAll({
      for (final prayer in QadaPrayer.values) prayer: 12,
    });

    expect(updated.prayers.values.map((item) => item.remaining), everyElement(12));
    expect(updated.prayers[QadaPrayer.fajr]!.completed, 1);
    expect(updated.prayers[QadaPrayer.fajr]!.total, 13);
    expect(updated.events, hasLength(1));
  });

  test('rejects incomplete or invalid all-prayer balance updates without mutation', () async {
    await tracker.setRemaining(QadaPrayer.fajr, 4);
    await expectLater(
      tracker.setRemainingForAll({QadaPrayer.fajr: 10}),
      throwsArgumentError,
    );
    await expectLater(
      tracker.setRemainingForAll({
        for (final prayer in QadaPrayer.values)
          prayer: prayer == QadaPrayer.isha ? -1 : 10,
      }),
      throwsArgumentError,
    );
    expect(tracker.load().prayers[QadaPrayer.fajr]!.remaining, 4);
  });


  test('migrates v1 balances and idempotency keys before removing legacy keys', () async {
    await preferences.setString(
      QadaPrayerTracker.storageKey,
      '{"prayers":{"fajr":{"total":8,"completed":2},"dhuhr":{"total":0,"completed":0},"asr":{"total":0,"completed":0},"maghrib":{"total":0,"completed":0},"isha":{"total":0,"completed":0}},"events":[{"prayer":"fajr","at":"2026-12-20T06:00:00.000Z"}]}',
    );
    await preferences.setStringList(
      QadaPrayerTracker.recordedMissedStorageKey,
      ['2026-12-28:asr'],
    );
    await preferences.setStringList(
      QadaPrayerTracker.completedMissedStorageKey,
      [],
    );

    await tracker.migrate();
    final migrated = tracker.load();
    expect(migrated.prayers[QadaPrayer.fajr]!.remaining, 6);
    expect(migrated.events, hasLength(1));
    expect(preferences.getString(QadaPrayerTracker.storageKeyV2), isNotNull);
    expect(preferences.getString(QadaPrayerTracker.storageKey), isNull);
    expect(preferences.getStringList(QadaPrayerTracker.recordedMissedStorageKey), isNull);

    await tracker.recordMissed(
      QadaPrayer.asr,
      missedAt: DateTime(2026, 12, 28, 8),
    );
    expect(tracker.load().prayers[QadaPrayer.asr]!.total, 0);
  });

  test('serializes concurrent duplicate missed-prayer writes', () async {
    final missedAt = DateTime(2026, 12, 28, 8);
    await Future.wait([
      tracker.recordMissed(QadaPrayer.fajr, missedAt: missedAt),
      tracker.recordMissed(QadaPrayer.fajr, missedAt: missedAt),
      tracker.recordMissed(QadaPrayer.fajr, missedAt: missedAt),
    ]);
    expect(tracker.load().prayers[QadaPrayer.fajr]!.total, 1);
  });

  test('duplicate completion remains blocked after constructing a new tracker', () async {
    final missedAt = DateTime(2026, 12, 28, 8);
    await tracker.recordMissed(QadaPrayer.dhuhr, missedAt: missedAt);
    await tracker.completeRecordedMissed(
      QadaPrayer.dhuhr,
      missedAt: missedAt,
      completedAt: missedAt,
    );
    final reopened = QadaPrayerTracker(await SharedPreferences.getInstance());
    await reopened.completeRecordedMissed(
      QadaPrayer.dhuhr,
      missedAt: missedAt,
      completedAt: missedAt,
    );
    expect(reopened.load().prayers[QadaPrayer.dhuhr]!.completed, 1);
    expect(reopened.load().prayers[QadaPrayer.dhuhr]!.remaining, 0);
  });

  test('corrupt v2 data throws and is preserved for recovery', () async {
    const corrupt = '{"version":2,"prayers":';
    await preferences.setString(QadaPrayerTracker.storageKeyV2, corrupt);
    expect(() => tracker.load(), throwsFormatException);
    expect(preferences.getString(QadaPrayerTracker.storageKeyV2), corrupt);
  });


  test('serializes duplicate writes from separate tracker instances', () async {
    final missedAt = DateTime(2026, 12, 28, 8);
    final secondTracker = QadaPrayerTracker(preferences);
    await Future.wait([
      tracker.recordMissed(QadaPrayer.isha, missedAt: missedAt),
      secondTracker.recordMissed(QadaPrayer.isha, missedAt: missedAt),
    ]);
    expect(tracker.load().prayers[QadaPrayer.isha]!.total, 1);
  });

}
