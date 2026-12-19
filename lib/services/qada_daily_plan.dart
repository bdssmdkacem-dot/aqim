import 'package:shared_preferences/shared_preferences.dart';

import 'qada_prayer_tracker.dart';

/// A gentle, opt-in daily target and reminder for the user's lifetime qada balance.
class QadaDailyPlan {
  static const storageKey = 'aqim_qada_daily_plan_v1';
  static const minimumTarget = 1;
  static const maximumTarget = 100;

  final int targetPerDay;
  final bool enabled;
  final bool paused;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;

  const QadaDailyPlan({
    this.targetPerDay = 1,
    this.enabled = false,
    this.paused = false,
    this.reminderEnabled = false,
    this.reminderHour = 20,
    this.reminderMinute = 30,
  });

  factory QadaDailyPlan.load(SharedPreferences preferences) {
    final target = preferences.getInt('${storageKey}_target') ?? 1;
    final hour = preferences.getInt('${storageKey}_reminder_hour') ?? 20;
    final minute = preferences.getInt('${storageKey}_reminder_minute') ?? 30;
    return QadaDailyPlan(
      targetPerDay: target.clamp(minimumTarget, maximumTarget).toInt(),
      enabled: preferences.getBool('${storageKey}_enabled') ?? false,
      paused: preferences.getBool('${storageKey}_paused') ?? false,
      reminderEnabled:
          preferences.getBool('${storageKey}_reminder_enabled') ?? false,
      reminderHour: hour.clamp(0, 23).toInt(),
      reminderMinute: minute.clamp(0, 59).toInt(),
    );
  }

  Future<void> save(SharedPreferences preferences) async {
    await preferences.setInt('${storageKey}_target', targetPerDay);
    await preferences.setBool('${storageKey}_enabled', enabled);
    await preferences.setBool('${storageKey}_paused', paused);
    await preferences.setBool(
      '${storageKey}_reminder_enabled',
      reminderEnabled,
    );
    await preferences.setInt(
      '${storageKey}_reminder_hour',
      reminderHour,
    );
    await preferences.setInt(
      '${storageKey}_reminder_minute',
      reminderMinute,
    );
  }

  QadaDailyPlan copyWith({
    int? targetPerDay,
    bool? enabled,
    bool? paused,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
  }) {
    return QadaDailyPlan(
      targetPerDay: targetPerDay ?? this.targetPerDay,
      enabled: enabled ?? this.enabled,
      paused: paused ?? this.paused,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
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

  String get reminderTimeLabel =>
      '${reminderHour.toString().padLeft(2, '0')}:${reminderMinute.toString().padLeft(2, '0')}';
}
