import 'package:shared_preferences/shared_preferences.dart';

import 'qada_prayer_tracker.dart';

/// A gentle, opt-in daily target for the user's lifetime qada balance.
class QadaDailyPlan {
  static const storageKey = 'aqim_qada_daily_plan_v1';
  static const minimumTarget = 1;
  static const maximumTarget = 100;

  final int targetPerDay;
  final bool enabled;
  final bool paused;

  const QadaDailyPlan({
    this.targetPerDay = 1,
    this.enabled = false,
    this.paused = false,
  });

  factory QadaDailyPlan.load(SharedPreferences preferences) {
    final target = preferences.getInt('${storageKey}_target') ?? 1;
    return QadaDailyPlan(
      targetPerDay: target.clamp(minimumTarget, maximumTarget).toInt(),
      enabled: preferences.getBool('${storageKey}_enabled') ?? false,
      paused: preferences.getBool('${storageKey}_paused') ?? false,
    );
  }

  Future<void> save(SharedPreferences preferences) async {
    await preferences.setInt('${storageKey}_target', targetPerDay);
    await preferences.setBool('${storageKey}_enabled', enabled);
    await preferences.setBool('${storageKey}_paused', paused);
  }

  QadaDailyPlan copyWith({
    int? targetPerDay,
    bool? enabled,
    bool? paused,
  }) {
    return QadaDailyPlan(
      targetPerDay: targetPerDay ?? this.targetPerDay,
      enabled: enabled ?? this.enabled,
      paused: paused ?? this.paused,
    );
  }

  int completedToday(QadaSnapshot snapshot, {DateTime? now}) {
    final date = now ?? DateTime.now();
    return snapshot.events.where((event) {
      final local = event.completedAt.toLocal();
      return local.year == date.year &&
          local.month == date.month &&
          local.day == date.day;
    }).length;
  }

  int remainingToday(QadaSnapshot snapshot, {DateTime? now}) {
    if (!enabled || paused) return 0;
    final dailyTargetRemaining =
        (targetPerDay - completedToday(snapshot, now: now))
            .clamp(0, targetPerDay)
            .toInt();
    return dailyTargetRemaining.clamp(0, snapshot.remaining).toInt();
  }

  int? estimatedDays(QadaSnapshot snapshot) {
    if (snapshot.remaining == 0) return 0;
    if (!enabled || paused || targetPerDay < minimumTarget) return null;
    return (snapshot.remaining + targetPerDay - 1) ~/ targetPerDay;
  }
}
