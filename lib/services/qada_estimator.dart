import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'qada_prayer_tracker.dart';

/// A user-authored period. The weekly values are estimates, not inferred facts.
class QadaEstimatePeriod {
  const QadaEstimatePeriod({
    required this.start,
    required this.end,
    required this.missedPerWeek,
    this.exemptDays = 0,
  });

  final DateTime start;
  final DateTime end;
  final Map<QadaPrayer, int> missedPerWeek;
  final int exemptDays;

  int get calendarDays => DateTime(end.year, end.month, end.day)
      .difference(DateTime(start.year, start.month, start.day)).inDays + 1;

  int get countableDays => (calendarDays - exemptDays).clamp(0, calendarDays).toInt();

  Map<QadaPrayer, int> estimate() => {
        for (final prayer in QadaPrayer.values)
          prayer: ((countableDays *
                      (missedPerWeek[prayer] ?? 0) /
                      7)
                  .round())
              .clamp(0, 1000000).toInt(),
      };

  Map<String, Object> toJson() => {
        'start': _dateKey(start),
        'end': _dateKey(end),
        'exemptDays': exemptDays,
        'missedPerWeek': {
          for (final prayer in QadaPrayer.values)
            prayer.name: missedPerWeek[prayer] ?? 0,
        },
      };

  factory QadaEstimatePeriod.fromJson(Map value) {
    final rawRates = value['missedPerWeek'];
    final rates = <QadaPrayer, int>{};
    for (final prayer in QadaPrayer.values) {
      final rate = rawRates is Map ? rawRates[prayer.name] : null;
      rates[prayer] = rate is num ? rate.toInt().clamp(0, 7).toInt() : 0;
    }
    return QadaEstimatePeriod(
      start: _parseDate(value['start']),
      end: _parseDate(value['end']),
      missedPerWeek: rates,
      exemptDays: value['exemptDays'] is num
          ? (value['exemptDays'] as num).toInt().clamp(0, 1000000).toInt()
          : 0,
    );
  }
}

class QadaEstimateProfile {
  const QadaEstimateProfile({
    required this.pubertyDate,
    this.obligationDate,
    this.periods = const [],
    this.previouslyCompleted = const {},
  });

  static const storageKey = 'aqim_qada_estimate_profile_v1';
  final DateTime pubertyDate;
  final DateTime? obligationDate;
  final List<QadaEstimatePeriod> periods;
  final Map<QadaPrayer, int> previouslyCompleted;

  DateTime get effectiveStart => _day(obligationDate ?? pubertyDate);

  Map<QadaPrayer, int> calculate({DateTime? through}) {
    final fractionalTotals = {for (final p in QadaPrayer.values) p: 0.0};
    final end = _day(through ?? DateTime.now());
    for (final period in periods) {
      final start = _day(period.start);
      final finish = _day(period.end);
      if (start.isBefore(effectiveStart) ||
          finish.isBefore(start) ||
          finish.isAfter(end)) {
        throw StateError('Invalid estimate period range.');
      }
      for (final prayer in QadaPrayer.values) {
        final missedPerWeek =
            (period.missedPerWeek[prayer] ?? 0).clamp(0, 7).toInt();
        fractionalTotals[prayer] =
            fractionalTotals[prayer]! + period.countableDays * missedPerWeek / 7;
      }
    }
    final sorted = [...periods]..sort((a, b) => a.start.compareTo(b.start));
    for (var i = 1; i < sorted.length; i++) {
      if (!_day(sorted[i].start).isAfter(_day(sorted[i - 1].end))) {
        throw StateError('Estimate periods must not overlap.');
      }
    }
    return {
      for (final prayer in QadaPrayer.values)
        prayer: fractionalTotals[prayer]!.round().clamp(0, 1000000).toInt(),
    };
  }

  Map<String, Object?> toJson() => {
        'version': 1,
        'pubertyDate': _dateKey(pubertyDate),
        'obligationDate': obligationDate == null ? null : _dateKey(obligationDate!),
        'periods': periods.map((p) => p.toJson()).toList(),
        'previouslyCompleted': {
          for (final prayer in QadaPrayer.values)
            prayer.name: previouslyCompleted[prayer] ?? 0,
        },
      };

  Future<void> save(SharedPreferences preferences) async {
    await preferences.setString(storageKey, jsonEncode(toJson()));
  }

  static QadaEstimateProfile? load(SharedPreferences preferences) {
    final raw = preferences.getString(storageKey);
    if (raw == null) return null;
    try {
      final value = jsonDecode(raw);
      if (value is! Map) return null;
      final rawPeriods = value['periods'];
      final rawCompleted = value['previouslyCompleted'];
      final previouslyCompleted = <QadaPrayer, int>{};
      for (final prayer in QadaPrayer.values) {
        final count = rawCompleted is Map ? rawCompleted[prayer.name] : null;
        previouslyCompleted[prayer] = count is num
            ? count.toInt().clamp(0, 1000000).toInt()
            : 0;
      }
      return QadaEstimateProfile(
        pubertyDate: _parseDate(value['pubertyDate']),
        obligationDate: value['obligationDate'] == null
            ? null
            : _parseDate(value['obligationDate']),
        periods: rawPeriods is List
            ? rawPeriods.whereType<Map>().map(QadaEstimatePeriod.fromJson).toList()
            : const [],
        previouslyCompleted: previouslyCompleted,
      );
    } catch (_) {
      return null;
    }
  }
}

DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime _parseDate(dynamic value) {
  if (value is! String) throw const FormatException('Invalid date');
  final parsed = DateTime.tryParse(value);
  if (parsed == null) throw const FormatException('Invalid date');
  return _day(parsed);
}
