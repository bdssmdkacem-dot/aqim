import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'qada_prayer_tracker.dart';

/// A transparent calendar-day estimate, not a religious ruling.
/// The user chooses the obligation start date and excluded days themselves.
class QadaLifetimeEstimate {
  final DateTime startDate;
  final DateTime endDate;
  final int excludedDays;

  const QadaLifetimeEstimate({
    required this.startDate,
    required this.endDate,
    this.excludedDays = 0,
  });

  int get elapsedDays {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    if (end.isBefore(start)) {
      throw ArgumentError.value(startDate, 'startDate', 'Must not be after endDate');
    }
    return end.difference(start).inDays + 1;
  }

  int get estimatedPerPrayer {
    final days = elapsedDays;
    if (excludedDays < 0 || excludedDays > days) {
      throw ArgumentError.value(excludedDays, 'excludedDays', 'Must be between 0 and elapsed days');
    }
    return days - excludedDays;
  }

  Map<QadaPrayer, int> get balances => {
    for (final prayer in QadaPrayer.values) prayer: estimatedPerPrayer,
  };

  static const storageKeyV2 = 'aqim_qada_lifetime_estimate_v2';
  static const startDateKey = 'aqim_qada_estimate_start_date_v1';
  static const excludedDaysKey = 'aqim_qada_estimate_excluded_days_v1';

  /// Reads the consolidated estimate, or legacy inputs without deleting them.
  /// A malformed v2 value is surfaced rather than silently replaced.
  static QadaLifetimeEstimate? load(
    SharedPreferences preferences, {
    required DateTime endDate,
  }) {
    final raw = preferences.getString(storageKeyV2);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> || decoded['version'] != 2) {
        throw const FormatException('Invalid qada lifetime estimate storage.');
      }
      final rawStart = decoded['startDate'];
      final start = _parseDateKey(rawStart);
      final excluded = decoded['excludedDays'];
      if (start == null || excluded is! int || excluded < 0) {
        throw const FormatException('Invalid qada lifetime estimate values.');
      }
      return _validated(
        startDate: start,
        endDate: endDate,
        excludedDays: excluded,
      );
    }

    final legacyStart = _parseDateKey(
      preferences.getString(startDateKey),
    );
    if (legacyStart == null) return null;
    final legacyExcluded = preferences.getInt(excludedDaysKey) ?? 0;
    if (legacyExcluded < 0) {
      throw const FormatException('Invalid legacy qada lifetime estimate.');
    }
    return _validated(
      startDate: legacyStart,
      endDate: endDate,
      excludedDays: legacyExcluded,
    );
  }

  static DateTime? _parseDateKey(Object? value) {
    if (value is! String ||
        !RegExp(r'^\\d{4}-\\d{2}-\\d{2}
    required DateTime startDate,
    required DateTime endDate,
    required int excludedDays,
  }) {
    if (startDate.year < 1900) {
      throw const FormatException('Invalid qada lifetime estimate start date.');
    }
    final estimate = QadaLifetimeEstimate(
      startDate: startDate,
      endDate: endDate,
      excludedDays: excludedDays,
    );
    try {
      // Validate saved values before passing them to date-picker UI.
      estimate.estimatedPerPrayer;
    } on ArgumentError {
      throw const FormatException('Invalid qada lifetime estimate range.');
    }
    return estimate;
  }

  /// Persists the estimate inputs as one preference value before removing
  /// legacy keys, avoiding a partially saved date/excluded-days pair.
  Future<void> save(SharedPreferences preferences) async {
    if (startDate.year < 1900) {
      throw ArgumentError.value(startDate, 'startDate', 'Must be on or after 1900');
    }
    final days = elapsedDays;
    if (excludedDays < 0 || excludedDays > days) {
      throw ArgumentError.value(
        excludedDays,
        'excludedDays',
        'Must be between 0 and elapsed days',
      );
    }
    final saved = await preferences.setString(
      storageKeyV2,
      jsonEncode({
        'version': 2,
        'startDate': _dateKey(startDate),
        'excludedDays': excludedDays,
      }),
    );
    if (!saved) throw StateError('Unable to persist qada estimate inputs.');
    await preferences.remove(startDateKey);
    await preferences.remove(excludedDaysKey);
  }

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
).hasMatch(value)) {
      return null;
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null || _dateKey(parsed) != value || parsed.year < 1900) {
      return null;
    }
    return parsed;
  }

  static QadaLifetimeEstimate _validated({
    required DateTime startDate,
    required DateTime endDate,
    required int excludedDays,
  }) {
    final estimate = QadaLifetimeEstimate(
      startDate: startDate,
      endDate: endDate,
      excludedDays: excludedDays,
    );
    try {
      // Validate saved values before passing them to date-picker UI.
      estimate.estimatedPerPrayer;
    } on ArgumentError {
      throw const FormatException('Invalid qada lifetime estimate range.');
    }
    return estimate;
  }

  /// Persists the estimate inputs as one preference value before removing
  /// legacy keys, avoiding a partially saved date/excluded-days pair.
  Future<void> save(SharedPreferences preferences) async {
    final days = elapsedDays;
    if (excludedDays < 0 || excludedDays > days) {
      throw ArgumentError.value(
        excludedDays,
        'excludedDays',
        'Must be between 0 and elapsed days',
      );
    }
    final saved = await preferences.setString(
      storageKeyV2,
      jsonEncode({
        'version': 2,
        'startDate': _dateKey(startDate),
        'excludedDays': excludedDays,
      }),
    );
    if (!saved) throw StateError('Unable to persist qada estimate inputs.');
    await preferences.remove(startDateKey);
    await preferences.remove(excludedDaysKey);
  }

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
