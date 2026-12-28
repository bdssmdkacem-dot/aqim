import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

enum QadaPrayer { fajr, dhuhr, asr, maghrib, isha }

extension QadaPrayerLabel on QadaPrayer {
  String get arabicName {
    switch (this) {
      case QadaPrayer.fajr: return 'الفجر';
      case QadaPrayer.dhuhr: return 'الظهر';
      case QadaPrayer.asr: return 'العصر';
      case QadaPrayer.maghrib: return 'المغرب';
      case QadaPrayer.isha: return 'العشاء';
    }
  }
}

class QadaPrayerProgress {
  final int total;
  final int completed;
  const QadaPrayerProgress({this.total = 0, this.completed = 0});
  int get remaining => (total - completed).clamp(0, total).toInt();
  double get fraction => total == 0 ? 0 : completed / total;
}

class QadaEvent {
  final QadaPrayer prayer;
  final DateTime completedAt;
  final String? sourceMissedKey;
  const QadaEvent({
    required this.prayer,
    required this.completedAt,
    this.sourceMissedKey,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QadaEvent &&
          other.prayer == prayer &&
          other.completedAt == completedAt &&
          other.sourceMissedKey == sourceMissedKey;

  @override
  int get hashCode => Object.hash(prayer, completedAt, sourceMissedKey);
}

class QadaSnapshot {
  final Map<QadaPrayer, QadaPrayerProgress> prayers;
  final List<QadaEvent> events;
  const QadaSnapshot({required this.prayers, required this.events});
  int get total => prayers.values.fold(0, (sum, item) => sum + item.total);
  int get completed => prayers.values.fold(0, (sum, item) => sum + item.completed);
  int get remaining => prayers.values.fold(0, (sum, item) => sum + item.remaining);
  double get fraction => total == 0 ? 0 : completed / total;

  factory QadaSnapshot.empty() => QadaSnapshot(
    prayers: {for (final prayer in QadaPrayer.values) prayer: const QadaPrayerProgress()},
    events: const [],
  );
}

/// Local-only tracker. No account, network request, analytics or ad dependency.
class QadaPrayerTracker {
  static const storageKey = 'aqim_qada_tracker_v1';
  static const _recordedMissedKey = '${storageKey}_recorded_missed_v1';
  static const _completedMissedKey = '${storageKey}_completed_missed_v1';
  final SharedPreferences _preferences;
  QadaPrayerTracker(this._preferences);

  QadaSnapshot load() {
    final raw = _preferences.getString(storageKey);
    if (raw == null || raw.isEmpty) return QadaSnapshot.empty();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return QadaSnapshot.empty();
      final rawPrayers = decoded['prayers'];
      final prayers = <QadaPrayer, QadaPrayerProgress>{};
      for (final prayer in QadaPrayer.values) {
        final item = rawPrayers is Map ? rawPrayers[prayer.name] : null;
        final total = item is Map ? _safeCount(item['total']) : 0;
        final completed = item is Map ? _safeCount(item['completed']).clamp(0, total).toInt() : 0;
        prayers[prayer] = QadaPrayerProgress(total: total, completed: completed);
      }
      final rawEvents = decoded['events'];
      final events = <QadaEvent>[];
      if (rawEvents is List) {
        for (final item in rawEvents) {
          if (item is! Map) continue;
          final prayerName = item['prayer'];
          final date = DateTime.tryParse(item['at']?.toString() ?? '');
          final matches = QadaPrayer.values.where((candidate) => candidate.name == prayerName);
          if (matches.isNotEmpty && date != null) {
            events.add(QadaEvent(
              prayer: matches.first,
              completedAt: date,
              sourceMissedKey: item['sourceMissedKey'] is String
                  ? item['sourceMissedKey'] as String
                  : null,
            ));
          }
        }
      }
      return QadaSnapshot(prayers: prayers, events: events.take(100).toList());
    } catch (_) {
      return QadaSnapshot.empty();
    }
  }

  Future<QadaSnapshot> setTotal(QadaPrayer prayer, int total) async {
    if (total < 0 || total > 1000000) {
      throw ArgumentError.value(total, 'total', 'Must be between 0 and 1,000,000');
    }
    final snapshot = load();
    final current = snapshot.prayers[prayer]!;
    if (total < current.completed) throw StateError('Total cannot be lower than completed prayers.');
    final updated = Map<QadaPrayer, QadaPrayerProgress>.from(snapshot.prayers)
      ..[prayer] = QadaPrayerProgress(total: total, completed: current.completed);
    return _save(QadaSnapshot(prayers: updated, events: snapshot.events));
  }

  /// Sets the outstanding lifetime balance, not the historical total.
  /// Previously completed prayers remain recorded and are added back to total.
  Future<QadaSnapshot> setRemaining(QadaPrayer prayer, int remaining) async {
    if (remaining < 0 || remaining > 1000000) {
      throw ArgumentError.value(
        remaining,
        'remaining',
        'Must be between 0 and 1,000,000',
      );
    }
    final snapshot = load();
    final current = snapshot.prayers[prayer]!;
    if (remaining > 1000000 - current.completed) {
      throw ArgumentError.value(
        remaining,
        'remaining',
        'Outstanding plus completed prayers cannot exceed 1,000,000',
      );
    }
    final updated = Map<QadaPrayer, QadaPrayerProgress>.from(snapshot.prayers)
      ..[prayer] = QadaPrayerProgress(
        total: current.completed + remaining,
        completed: current.completed,
      );
    return _save(QadaSnapshot(prayers: updated, events: snapshot.events));
  }

  /// Replaces all five outstanding balances in one persisted snapshot.
  /// Previously completed counts and completion history are preserved.
  Future<QadaSnapshot> setRemainingForAll(
    Map<QadaPrayer, int> remainingByPrayer,
  ) async {
    if (remainingByPrayer.length != QadaPrayer.values.length ||
        QadaPrayer.values.any((prayer) => !remainingByPrayer.containsKey(prayer))) {
      throw ArgumentError('A remaining balance is required for each obligatory prayer.');
    }
    final snapshot = load();
    final updated = <QadaPrayer, QadaPrayerProgress>{};
    for (final prayer in QadaPrayer.values) {
      final remaining = remainingByPrayer[prayer]!;
      final current = snapshot.prayers[prayer]!;
      if (remaining < 0 || remaining > 1000000 - current.completed) {
        throw ArgumentError.value(remaining, prayer.name, 'Invalid outstanding balance.');
      }
      updated[prayer] = QadaPrayerProgress(
        total: current.completed + remaining,
        completed: current.completed,
      );
    }
    return _save(QadaSnapshot(prayers: updated, events: snapshot.events));
  }

  String _missedEntryKey(QadaPrayer prayer, DateTime date) {
    final local = date.toLocal();
    final day = '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
    return '$day:${prayer.name}';
  }

  /// Adds a newly confirmed missed prayer to the lifetime balance once.
  /// The date/prayer key prevents duplicate taps or repeated app launches
  /// from counting the same missed prayer more than once.
  Future<QadaSnapshot> recordMissed(
    QadaPrayer prayer, {
    DateTime? missedAt,
  }) async {
    final key = _missedEntryKey(prayer, missedAt ?? DateTime.now());
    final recorded = _preferences.getStringList(_recordedMissedKey) ?? [];
    if (recorded.contains(key)) return load();

    final snapshot = load();
    final current = snapshot.prayers[prayer]!;
    if (current.total >= 1000000) {
      throw StateError('The qada balance limit has been reached.');
    }
    final updatedPrayers = Map<QadaPrayer, QadaPrayerProgress>.from(
      snapshot.prayers,
    )..[prayer] = QadaPrayerProgress(
        total: current.total + 1,
        completed: current.completed,
      );
    final updated = QadaSnapshot(
      prayers: updatedPrayers,
      events: snapshot.events,
    );
    await _save(updated);
    recorded.add(key);
    await _preferences.setStringList(_recordedMissedKey, recorded);
    return updated;
  }

  /// Completes the current day's missed entry only when that entry was
  /// created by this tracker. Older daily-status records cannot consume a
  /// user's manually entered historical qada balance.
  Future<QadaSnapshot> completeRecordedMissed(
    QadaPrayer prayer, {
    DateTime? missedAt,
    DateTime? completedAt,
  }) async {
    final key = _missedEntryKey(prayer, missedAt ?? DateTime.now());
    final recorded = _preferences.getStringList(_recordedMissedKey) ?? [];
    final completed = _preferences.getStringList(_completedMissedKey) ?? [];
    if (!recorded.contains(key) || completed.contains(key)) return load();

    final snapshot = load();
    final current = snapshot.prayers[prayer]!;
    if (current.remaining == 0) return snapshot;

    final updatedPrayers = Map<QadaPrayer, QadaPrayerProgress>.from(
      snapshot.prayers,
    )..[prayer] = QadaPrayerProgress(
        total: current.total,
        completed: current.completed + 1,
      );
    final events = [
      QadaEvent(
        prayer: prayer,
        completedAt: (completedAt ?? DateTime.now()).toUtc(),
        sourceMissedKey: key,
      ),
      ...snapshot.events,
    ].take(100).toList();
    final updated = QadaSnapshot(prayers: updatedPrayers, events: events);
    await _save(updated);
    completed.add(key);
    await _preferences.setStringList(_completedMissedKey, completed);
    return updated;
  }

  Future<QadaSnapshot> markCompleted(
    QadaPrayer prayer, {
    DateTime? completedAt,
  }) async {
    final snapshot = load();
    final current = snapshot.prayers[prayer]!;
    if (current.remaining == 0) {
      throw StateError('No remaining prayers for this prayer.');
    }

    final recorded = _preferences.getStringList(_recordedMissedKey) ?? [];
    final completedMissed =
        _preferences.getStringList(_completedMissedKey) ?? [];
    final todayKey = _missedEntryKey(prayer, DateTime.now());
    String? sourceKey;
    if (recorded.contains(todayKey) && !completedMissed.contains(todayKey)) {
      sourceKey = todayKey;
    } else {
      for (final key in recorded.reversed) {
        if (key.endsWith(':${prayer.name}') &&
            !completedMissed.contains(key)) {
          sourceKey = key;
          break;
        }
      }
    }

    final updated = Map<QadaPrayer, QadaPrayerProgress>.from(snapshot.prayers)
      ..[prayer] = QadaPrayerProgress(
        total: current.total,
        completed: current.completed + 1,
      );
    final events = [
      QadaEvent(
        prayer: prayer,
        completedAt: (completedAt ?? DateTime.now()).toUtc(),
        sourceMissedKey: sourceKey,
      ),
      ...snapshot.events,
    ].take(100).toList();
    final result = QadaSnapshot(prayers: updated, events: events);
    await _save(result);
    if (sourceKey != null) {
      completedMissed.add(sourceKey);
      await _preferences.setStringList(_completedMissedKey, completedMissed);
    }
    return result;
  }

  Future<QadaSnapshot> undoLast(QadaPrayer prayer) async {
    final snapshot = load();
    final index = snapshot.events.indexWhere((event) => event.prayer == prayer);
    if (index < 0) return snapshot;
    final current = snapshot.prayers[prayer]!;
    final updated = Map<QadaPrayer, QadaPrayerProgress>.from(snapshot.prayers)
      ..[prayer] = QadaPrayerProgress(
        total: current.total,
        completed: (current.completed - 1).clamp(0, current.total).toInt(),
      );
    final removedEvent = snapshot.events[index];
    final events = List<QadaEvent>.from(snapshot.events)..removeAt(index);
    final sourceKey = removedEvent.sourceMissedKey;
    if (sourceKey != null) {
      final completedMissed =
          _preferences.getStringList(_completedMissedKey) ?? [];
      if (completedMissed.remove(sourceKey)) {
        await _preferences.setStringList(_completedMissedKey, completedMissed);
      }
    }
    return _save(QadaSnapshot(prayers: updated, events: events));
  }

  Future<QadaSnapshot> _save(QadaSnapshot snapshot) async {
    final payload = {
      'version': 1,
      'prayers': {
        for (final prayer in QadaPrayer.values)
          prayer.name: {'total': snapshot.prayers[prayer]!.total, 'completed': snapshot.prayers[prayer]!.completed},
      },
      'events': snapshot.events.map((event) => {
        'prayer': event.prayer.name,
        'at': event.completedAt.toUtc().toIso8601String(),
        if (event.sourceMissedKey != null)
          'sourceMissedKey': event.sourceMissedKey,
      }).toList(),
    };
    await _preferences.setString(storageKey, jsonEncode(payload));
    return snapshot;
  }

  static int _safeCount(dynamic value) {
    if (value is int) return value.clamp(0, 1000000).toInt();
    if (value is num && value.isFinite) return value.toInt().clamp(0, 1000000).toInt();
    return 0;
  }
}
