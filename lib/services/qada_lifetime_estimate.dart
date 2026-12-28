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

  static const startDateKey = 'aqim_qada_estimate_start_date_v1';
  static const excludedDaysKey = 'aqim_qada_estimate_excluded_days_v1';

  Future<void> save(SharedPreferences preferences) async {
    await preferences.setString(startDateKey, _dateKey(startDate));
    await preferences.setInt(excludedDaysKey, excludedDays);
  }

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
