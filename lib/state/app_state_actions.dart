import 'package:shared_preferences/shared_preferences.dart';

import '../models/prayer.dart';
import '../services/notification_inbox_service.dart';
import '../services/notification_service.dart';
import '../services/qada_prayer_tracker.dart';
import 'app_state.dart';

/// UI-facing actions kept separate from the core state implementation.
extension AppStateActions on AppState {
  Future<void> completeOnboarding() async {
    onboardingComplete = true;
    notifyAppStateChanged();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('ob_complete', true);
  }

  Future<void> markDone(Prayer prayer) async {
    final wasMissed = todayStatus[prayer] == PrayerStatus.missed;
    todayStatus[prayer] = PrayerStatus.done;
    todayReasons.remove(prayer);
    await _persistActions();
    if (wasMissed) await _clearMissedPrayerArtifacts(prayer);
    notifyAppStateChanged();
  }

  /// Records an explicitly confirmed qada prayer exactly once, even when the
  /// user confirms it directly from the post-prayer notification.
  Future<void> markQada(Prayer prayer) async {
    if (todayStatus[prayer] == PrayerStatus.done) return;
    final preferences = await SharedPreferences.getInstance();
    final tracker = QadaPrayerTracker(preferences);
    final qadaPrayer = _qadaPrayer(prayer);
    final progress = tracker.load().prayers[qadaPrayer]!;
    if (progress.remaining > 0) {
      // Consume one existing lifetime balance entry. Do not inflate the
      // historical total merely to mark a qada prayer as completed.
      await tracker.markCompleted(qadaPrayer);
    } else {
      // Preserve a completion record even when the user has not entered a
      // historical balance yet.
      await tracker.recordMissed(qadaPrayer);
      await tracker.completeRecordedMissed(qadaPrayer);
    }
    todayStatus[prayer] = PrayerStatus.done;
    todayReasons.remove(prayer);
    await _persistActions();
    await _clearMissedPrayerArtifacts(prayer);
    notifyAppStateChanged();
  }

  Future<void> _clearMissedPrayerArtifacts(Prayer prayer) async {
    final now = DateTime.now();
    final dateKey =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await NotificationInboxService.instance
        .removeMissedPrayer(dateKey, prayer.name);
    await NotificationService.instance.cancelMissedPrayer(prayer);
  }

  Future<void> markMissed(
    Prayer prayer,
    String reason, {
    bool addToQada = false,
  }) async {
    // Never increment the miss tally twice for the same current missed state.
    // The user may still explicitly add that existing entry to the qada balance.
    if (todayStatus[prayer] == PrayerStatus.missed) {
      if (addToQada) {
        final preferences = await SharedPreferences.getInstance();
        await QadaPrayerTracker(preferences).recordMissed(_qadaPrayer(prayer));
        notifyAppStateChanged();
      }
      return;
    }

    final previousStatus = todayStatus[prayer] ?? PrayerStatus.pending;
    final previousReason = todayReasons[prayer];
    final previousTally = missTally[prayer] ?? 0;
    todayStatus[prayer] = PrayerStatus.missed;
    todayReasons[prayer] = reason;
    missTally[prayer] = previousTally + 1;
    try {
      if (addToQada) {
        final preferences = await SharedPreferences.getInstance();
        await QadaPrayerTracker(preferences).recordMissed(_qadaPrayer(prayer));
      }
      await _persistActions();
    } catch (_) {
      todayStatus[prayer] = previousStatus;
      if (previousReason == null) {
        todayReasons.remove(prayer);
      } else {
        todayReasons[prayer] = previousReason;
      }
      missTally[prayer] = previousTally;
      rethrow;
    }

    // Create the inbox card at the moment the prayer becomes missed, rather
    // than waiting for the user to open the bell.
    final now = DateTime.now();
    final dateKey =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await NotificationInboxService.instance.add(
      id: 'missed-prayer-$dateKey-${prayer.name}',
      title: 'صلاة فائتة: ${prayer.arabicName}',
      body:
          'سجّل حالتها، واختر إن كنت تريد إضافتها إلى رصيد القضاء.',
      createdAt: now,
    );
    notifyAppStateChanged();
  }

  int? percentForDate(DateTime date) {
    final key = _dateKey(date);
    if (key == _dateKey(DateTime.now())) {
      final active = activePrayers;
      if (active.isEmpty) return 0;
      final done =
          active.where((p) => todayStatus[p] == PrayerStatus.done).length;
      return ((done / active.length) * 100).round();
    }
    return dailyHistory[key];
  }

  /// Returns the recorded prayer statuses for a calendar day.
  /// The current day is always backed by the live state; historical days are
  /// read from the persisted per-day history. Returns null when no historical
  /// record exists for the requested day.
  Map<Prayer, PrayerStatus>? prayerStatusForDate(DateTime date) {
    final key = _dateKey(date);
    if (key == _dateKey(DateTime.now())) {
      return Map<Prayer, PrayerStatus>.from(todayStatus);
    }
    final statuses = dailyPrayerHistory[key];
    return statuses == null ? null : Map<Prayer, PrayerStatus>.from(statuses);
  }

  /// Overall commitment across all recorded prayer days, including today.
  int? get overallCommitmentPercent {
    var completed = 0;
    var recorded = 0;

    for (final statuses in dailyPrayerHistory.values) {
      for (final prayer in activePrayers) {
        final status = statuses[prayer];
        if (status == null) continue;
        recorded++;
        if (status == PrayerStatus.done) completed++;
      }
    }

    final todayRecorded = activePrayers
        .where((prayer) => todayStatus[prayer] != PrayerStatus.pending)
        .toList();
    recorded += todayRecorded.length;
    completed += todayRecorded
        .where((prayer) => todayStatus[prayer] == PrayerStatus.done)
        .length;

    if (recorded == 0) return null;
    return ((completed / recorded) * 100).round().clamp(0, 100);
  }

  Prayer? get weakestPrayer {
    Prayer? weakest;
    var lowest = double.infinity;
    for (final prayer in activePrayers) {
      var total = 0;
      var done = 0;
      for (final statuses in dailyPrayerHistory.values) {
        final status = statuses[prayer];
        if (status == null) continue;
        total++;
        if (status == PrayerStatus.done) done++;
      }
      final todayStatusValue = todayStatus[prayer];
      if (todayStatusValue != null) {
        total++;
        if (todayStatusValue == PrayerStatus.done) done++;
      }
      final score = total == 0 ? 1.0 : done / total;
      if (score < lowest) {
        lowest = score;
        weakest = prayer;
      }
    }
    return weakest;
  }

  int get missedTodayCount => todayStatus.values
      .where((status) => status == PrayerStatus.missed)
      .length;

  List<Prayer> get missedTodayPrayers => activePrayers
      .where((p) => todayStatus[p] == PrayerStatus.missed)
      .toList();

  QadaPrayer _qadaPrayer(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr:
        return QadaPrayer.fajr;
      case Prayer.dhuhr:
        return QadaPrayer.dhuhr;
      case Prayer.asr:
        return QadaPrayer.asr;
      case Prayer.maghrib:
        return QadaPrayer.maghrib;
      case Prayer.isha:
        return QadaPrayer.isha;
    }
  }

  Future<void> _persistActions() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'today_status',
      activePrayers
          .map((p) => (todayStatus[p] ?? PrayerStatus.pending).name)
          .toList(),
    );
    await prefs.setStringList(
      'today_reasons',
      todayReasons.entries.map((e) => '${e.key.name}:${e.value}').toList(),
    );
    await prefs.setStringList(
      'miss_tally',
      missTally.entries.map((e) => '${e.key.name}:${e.value}').toList(),
    );
  }

  String _dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
