import 'package:aqim/models/prayer.dart';
import 'package:aqim/services/qada_prayer_tracker.dart';
import 'package:aqim/state/app_state.dart';
import 'package:aqim/state/app_state_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('the user can record a missed prayer without disclosing a reason', () async {
    final state = AppState();
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);

    expect(missedReasons, contains('أفضل عدم تحديد السبب'));
    await state.markMissed(Prayer.isha, 'أفضل عدم تحديد السبب');

    expect(tracker.load().prayers[QadaPrayer.isha]!.remaining, 0);
    expect(state.todayReasons[Prayer.isha], 'أفضل عدم تحديد السبب');

    await state.markQada(Prayer.isha);
    final completed = tracker.load().prayers[QadaPrayer.isha]!;
    expect(completed.total, 1);
    expect(completed.completed, 1);
  });

  test('confirming a missed prayer adds it once and qada completion closes it',
      () async {
    final state = AppState();
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);

    await state.markMissed(Prayer.fajr, 'انشغال', addToQada: true);
    expect(tracker.load().prayers[QadaPrayer.fajr]!.remaining, 1);

    await state.markMissed(Prayer.fajr, 'انشغال');
    expect(tracker.load().prayers[QadaPrayer.fajr]!.remaining, 1);

    await state.markQada(Prayer.fajr);
    final completed = tracker.load().prayers[QadaPrayer.fajr]!;
    expect(completed.remaining, 0);
    expect(completed.completed, 1);

    await state.markQada(Prayer.fajr);
    expect(tracker.load().prayers[QadaPrayer.fajr]!.completed, 1);
  });

  test('confirming a previously missed prayer as performed closes its qada entry',
      () async {
    final state = AppState();
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);

    await state.markMissed(
      Prayer.dhuhr,
      'نسيت',
      addToQada: true,
    );
    await state.markDone(Prayer.dhuhr);

    final correctedStatus = tracker.load().prayers[QadaPrayer.dhuhr]!;
    expect(correctedStatus.total, 1);
    expect(correctedStatus.completed, 0);
    expect(correctedStatus.remaining, 1);

    expect(state.todayStatus[Prayer.dhuhr], PrayerStatus.done);
  });

  test('qada screen completion and missed card cannot count the same prayer twice',
      () async {
    final state = AppState();
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);

    await state.markMissed(
      Prayer.fajr,
      'نسيت',
      addToQada: true,
    );
    await tracker.markCompleted(QadaPrayer.fajr);
    await state.markQada(Prayer.fajr);

    final progress = tracker.load().prayers[QadaPrayer.fajr]!;
    expect(progress.total, 1);
    expect(progress.completed, 1);
    expect(progress.remaining, 0);
  });

  test('a previously recorded missed status can be added to qada later', () async {
    final state = AppState();
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);

    await state.markMissed(Prayer.maghrib, 'كنت خارج المنزل');
    expect(tracker.load().remaining, 0);

    await state.markMissed(
      Prayer.maghrib,
      'كنت خارج المنزل',
      addToQada: true,
    );
    expect(tracker.load().prayers[QadaPrayer.maghrib]!.remaining, 1);
    expect(state.missTally[Prayer.maghrib], 1);
  });

  test('a user can confirm qada directly from a prayer notification', () async {
    final state = AppState();
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);

    await state.markQada(Prayer.asr);

    final progress = tracker.load().prayers[QadaPrayer.asr]!;
    expect(progress.total, 1);
    expect(progress.completed, 1);
    expect(progress.remaining, 0);
    expect(state.todayStatus[Prayer.asr], PrayerStatus.done);
  });

  test('direct qada completion consumes an existing historical balance', () async {
    final state = AppState();
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);
    await tracker.setRemaining(QadaPrayer.dhuhr, 12);

    await state.markQada(Prayer.dhuhr);

    final progress = tracker.load().prayers[QadaPrayer.dhuhr]!;
    expect(progress.total, 12);
    expect(progress.completed, 1);
    expect(progress.remaining, 11);
    expect(state.todayStatus[Prayer.dhuhr], PrayerStatus.done);
  });

  test('marking an already completed prayer does not create qada debt', () async {
    final state = AppState();
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);

    await state.markDone(Prayer.dhuhr);
    expect(tracker.load().remaining, 0);
    expect(tracker.load().total, 0);
  });
}
