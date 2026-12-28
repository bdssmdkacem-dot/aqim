import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'qada_prayer_tracker.dart';

/// A gentle, opt-in daily target and reminder for the user's lifetime qada balance.
class QadaDailyPlan {
  static const storageKey = 'aqim_qada_daily_plan_v1';
  static const storageKeyV2 = 'aqim_qada_daily_plan_v2';
  static const minimumTarget = 1;
  static const maximumTarget = 100;

  static const _legacyTarget = '${storageKey}_target';
  static const _legacyEnabled = '${storageKey}_enabled';
  static const _legacyPaused = '${storageKey}_paused';
  static const _legacyReminderEnabled = '${storageKey}_reminder_enabled';
  static const _legacyReminderHour = '${storageKey}_reminder_hour';
  static const _legacyReminderMinute = '${storageKey}_reminder_minute';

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
    final current = preferences.getString(storageKeyV2);
    if (current != null && current.isNotEmpty) {
      final decoded = jsonDecode(current);
      if (decoded is! Map<String, dynamic> || decoded['version'] != 2) {
        throw const FormatException('Invalid qada daily plan storage.');
      }
      return QadaDailyPlan(
        targetPerDay: _boundedInt(decoded['targetPerDay'], minimumTarget, maximumTarget),
        enabled: _boolValue(decoded['enabled']),
        paused: _boolValue(decoded['paused']),
        reminderEnabled: _boolValue(decoded['reminderEnabled']),
        reminderHour: _boundedInt(decoded['reminderHour'], 0, 23),
        reminderMinute: _boundedInt(decoded['reminderMinute'], 0, 59),
      );
    }

    // Read legacy keys without deleting them. migrate()/save() removes them
    // only after the consolidated v2 value is persisted successfully.
    return QadaDailyPlan(
      targetPerDay: (preferences.getInt(_legacyTarget) ?? 1)
          .clamp(minimumTarget, maximumTarget)
          .toInt(),
      enabled: preferences.getBool(_legacyEnabled) ?? false,
      paused: preferences.getBool(_legacyPaused) ?? false,
      reminderEnabled: preferences.getBool(_legacyReminderEnabled) ?? false,
      reminderHour: (preferences.getInt(_legacyReminderHour) ?? 20).clamp(0, 23).toInt(),
      reminderMinute: (preferences.getInt(_legacyReminderMinute) ?? 30).clamp(0, 59).toInt(),
    );
  }

  Future<void> migrate(SharedPreferences preferences) async {
    if (preferences.getString(storageKeyV2) == null) {
      await save(preferences);
    }
  }

  Future<void> save(SharedPreferences preferences) async {
    if (targetPerDay < minimumTarget ||
        targetPerDay > maximumTarget ||
        reminderHour < 0 ||
        reminderHour > 23 ||
        reminderMinute < 0 ||
        reminderMinute > 59) {
      throw ArgumentError('Invalid qada daily plan settings.');
    }
    final payload = {
      'version': 2,
      'targetPerDay': targetPerDay,
      'enabled': enabled,
      'paused': paused,
      'reminderEnabled': reminderEnabled,
      'reminderHour': reminderHour,
      'reminderMinute': reminderMinute,
    };
    final saved = await preferences.setString(storageKeyV2, jsonEncode(payload));
    if (!saved) throw StateError('Unable to persist qada daily plan.');

    await preferences.remove(_legacyTarget);
    await preferences.remove(_legacyEnabled);
    await preferences.remove(_legacyPaused);
    await preferences.remove(_legacyReminderEnabled);
    await preferences.remove(_legacyReminderHour);
    await preferences.remove(_legacyReminderMinute);
  }

  static int _boundedInt(dynamic value, int minimum, int maximum) {
    if (value is! int || value < minimum || value > maximum) {
      throw const FormatException('Invalid qada daily plan value.');
    }
    return value;
  }

  static bool _boolValue(dynamic value) {
    if (value is! bool) {
      throw const FormatException('Invalid qada daily plan flag.');
    }
    return value;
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
