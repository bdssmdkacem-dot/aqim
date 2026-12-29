import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

enum QadaPrayer { fajr, dhuhr, asr, maghrib, isha }

extension QadaPrayerLabel on QadaPrayer {
  String get arabicName {
    switch (this) {
      case QadaPrayer.fajr:
        return 'الفجر';
      case QadaPrayer.dhuhr:
        return 'الظهر';
      case QadaPrayer.asr:
        return 'العصر';
      case QadaPrayer.maghrib:
        return 'المغرب';
      case QadaPrayer.isha:
        return 'العشاء';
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
        prayers: {
          for (final prayer in QadaPrayer.values)
            prayer: const QadaPrayerProgress(),
        },
        events: const [],
      );
}

class _QadaStoreState {
  final QadaSnapshot snapshot;
  final Set<String> recordedMissedKeys;
  final Set<String> completedMissedKeys;

  const _QadaStoreState({
    required this.snapshot,
    required this.recordedMissedKeys,
    required this.completedMissedKeys,
  });
}

/// Local-only tracker. Balances, history and idempotency metadata are stored
/// together in one versioned preference value.
class QadaPrayerTracker {
  /// Legacy v1 keys are retained until the v2 value is safely written.
  static const storageKey = 'aqim_qada_tracker_v1';
  static const storageKeyV2 = 'aqim_qada_tracker_v2';
  static const recordedMissedStorageKey = '${storageKey}_recorded_missed_v1';
  static const completedMissedStorageKey = '${storageKey}_completed_missed_v1';

  final SharedPreferences _preferences;
  static final Expando<Future<void>> _writeQueues = Expando<Future<void>>();

  QadaPrayerTracker(this._preferences);

  Future<T> _exclusive<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    final previous = _writeQueues[_preferences] ?? Future<void>.value();
    final next = previous.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    _writeQueues[_preferences] = next;
    return completer.future;
  }

  /// Reads v1 data and migrates it into v2 without deleting legacy values
  /// until the single v2 value has been written successfully.
  Future<QadaSnapshot> migrate() => _exclusive(() async {
        final state = _readState();
        if (_preferences.getString(storageKeyV2) == null) {
          await _writeState(state);
        }
        return state.snapshot;
      });

  QadaSnapshot load() => _readState().snapshot;

  _QadaStoreState _readState() {
    final current = _preferences.getString(storageKeyV2);
    if (current != null && current.isNotEmpty) {
      return _decodeState(current);
    }

    final legacy = _preferences.getString(storageKey);
    final snapshot = legacy == null || legacy.isEmpty
        ? QadaSnapshot.empty()
        : _decodeSnapshot(legacy);
    return _QadaStoreState(
      snapshot: snapshot,
      recordedMissedKeys:
          (_preferences.getStringList(recordedMissedStorageKey) ?? const [])
              .toSet(),
      completedMissedKeys:
          (_preferences.getStringList(completedMissedStorageKey) ?? const [])
              .toSet(),
    );
  }

  _QadaStoreState _decodeState(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> || decoded['version'] != 2) {
      throw const FormatException('Invalid or unsupported qada storage.');
    }
    return _QadaStoreState(
      snapshot: _decodeSnapshotMap(decoded),
      recordedMissedKeys: _stringSet(decoded['recordedMissedKeys']),
      completedMissedKeys: _stringSet(decoded['completedMissedKeys']),
    );
  }

  QadaSnapshot _decodeSnapshot(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid legacy qada storage.');
    }
    return _decodeSnapshotMap(decoded);
  }

  QadaSnapshot _decodeSnapshotMap(Map<String, dynamic> decoded) {
    final rawPrayers = decoded['prayers'];
    if (rawPrayers is! Map) {
      throw const FormatException('Qada prayer balances are missing.');
    }
    final prayers = <QadaPrayer, QadaPrayerProgress>{};
    for (final prayer in QadaPrayer.values) {
      final item = rawPrayers[prayer.name];
      if (item is! Map) {
        throw FormatException('Missing qada balance for ${prayer.name}.');
      }
      final total = _strictCount(item['total']);
      final completed = _strictCount(item['completed']);
      if (completed > total) {
        throw FormatException('Invalid completed count for ${prayer.name}.');
      }
      prayers[prayer] = QadaPrayerProgress(total: total, completed: completed);
    }

    final rawEvents = decoded['events'];
    if (rawEvents is! List) {
      throw const FormatException('Qada event history is missing.');
    }
    final events = <QadaEvent>[];
    for (final item in rawEvents) {
      if (item is! Map) {
        throw const FormatException('Invalid qada history entry.');
      }
      final prayerName = item['prayer'];
      final matches =
          QadaPrayer.values.where((candidate) => candidate.name == prayerName);
      final date = DateTime.tryParse(item['at']?.toString() ?? '');
      if (matches.isEmpty || date == null) {
        throw const FormatException('Invalid qada history entry.');
      }
      events.add(QadaEvent(
        prayer: matches.first,
        completedAt: date,
        sourceMissedKey: item['sourceMissedKey'] is String
            ? item['sourceMissedKey'] as String
            : null,
      ));
    }
    return QadaSnapshot(prayers: prayers, events: events.take(100).toList());
  }

  Set<String> _stringSet(dynamic value) {
    if (value == null) return <String>{};
    if (value is! List || value.any((item) => item is! String)) {
      throw const FormatException('Invalid qada idempotency metadata.');
    }
    return value.cast<String>().toSet();
  }

  int _strictCount(dynamic value) {
    if (value is! int || value < 0 || value > 1000000) {
      throw const FormatException('Invalid qada balance value.');
    }
    return value;
  }

  Future<QadaSnapshot> _writeState(_QadaStoreState state) async {
    final snapshot = state.snapshot;
    final payload = {
      'version': 2,
      'prayers': {
        for (final prayer in QadaPrayer.values)
          prayer.name: {
            'total': snapshot.prayers[prayer]!.total,
            'completed': snapshot.prayers[prayer]!.completed,
          },
      },
      'events': snapshot.events.map((event) => {
            'prayer': event.prayer.name,
            'at': event.completedAt.toUtc().toIso8601String(),
            if (event.sourceMissedKey != null)
              'sourceMissedKey': event.sourceMissedKey,
          }).toList(),
      'recordedMissedKeys': state.recordedMissedKeys.toList()..sort(),
      'completedMissedKeys': state.completedMissedKeys.toList()..sort(),
    };
    final saved = await _preferences.setString(storageKeyV2, jsonEncode(payload));
    if (!saved) throw StateError('Unable to persist qada data.');

    // Legacy keys are deleted only after the replacement value is committed.
    await _preferences.remove(storageKey);
    await _preferences.remove(recordedMissedStorageKey);
    await _preferences.remove(completedMissedStorageKey);
    return snapshot;
  }

  Future<QadaSnapshot> _mutate(
    QadaSnapshot Function(_QadaStoreState state) transform,
  ) =>
      _exclusive(() async {
        final state = _readState();
        final snapshot = transform(state);
        return _writeState(_QadaStoreState(
          snapshot: snapshot,
          recordedMissedKeys: state.recordedMissedKeys,
          completedMissedKeys: state.completedMissedKeys,
        ));
      });

  Future<QadaSnapshot> setTotal(QadaPrayer prayer, int total) async {
    if (total < 0 || total > 1000000) {
      throw ArgumentError.value(total, 'total', 'Must be between 0 and 1,000,000');
    }
    return _mutate((state) {
      final current = state.snapshot.prayers[prayer]!;
      if (total < current.completed) {
        throw StateError('Total cannot be lower than completed prayers.');
      }
      final updated = Map<QadaPrayer, QadaPrayerProgress>.from(state.snapshot.prayers)
        ..[prayer] = QadaPrayerProgress(
          total: total,
          completed: current.completed,
        );
      return QadaSnapshot(prayers: updated, events: state.snapshot.events);
    });
  }

  Future<QadaSnapshot> setRemaining(QadaPrayer prayer, int remaining) async {
    if (remaining < 0 || remaining > 1000000) {
      throw ArgumentError.value(remaining, 'remaining', 'Invalid outstanding balance.');
    }
    return _mutate((state) {
      final current = state.snapshot.prayers[prayer]!;
      if (remaining > 1000000 - current.completed) {
        throw ArgumentError.value(remaining, 'remaining', 'Outstanding plus completed prayers cannot exceed 1,000,000');
      }
      final updated = Map<QadaPrayer, QadaPrayerProgress>.from(state.snapshot.prayers)
        ..[prayer] = QadaPrayerProgress(
          total: current.completed + remaining,
          completed: current.completed,
        );
      return QadaSnapshot(prayers: updated, events: state.snapshot.events);
    });
  }

  Future<QadaSnapshot> setRemainingForAll(
    Map<QadaPrayer, int> remainingByPrayer,
  ) async {
    if (remainingByPrayer.length != QadaPrayer.values.length ||
        QadaPrayer.values.any((prayer) => !remainingByPrayer.containsKey(prayer))) {
      throw ArgumentError('A remaining balance is required for each obligatory prayer.');
    }
    return _mutate((state) {
      final updated = <QadaPrayer, QadaPrayerProgress>{};
      for (final prayer in QadaPrayer.values) {
        final remaining = remainingByPrayer[prayer]!;
        final current = state.snapshot.prayers[prayer]!;
        if (remaining < 0 || remaining > 1000000 - current.completed) {
          throw ArgumentError.value(remaining, prayer.name, 'Invalid outstanding balance.');
        }
        updated[prayer] = QadaPrayerProgress(
          total: current.completed + remaining,
          completed: current.completed,
        );
      }
      return QadaSnapshot(prayers: updated, events: state.snapshot.events);
    });
  }

  String _missedEntryKey(QadaPrayer prayer, DateTime date) {
    final local = date.toLocal();
    final day = '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
    return '$day:${prayer.name}';
  }

  Future<QadaSnapshot> recordMissed(QadaPrayer prayer, {DateTime? missedAt}) =>
      _exclusive(() async {
        final state = _readState();
        final key = _missedEntryKey(prayer, missedAt ?? DateTime.now());
        if (state.recordedMissedKeys.contains(key)) return state.snapshot;
        final current = state.snapshot.prayers[prayer]!;
        if (current.total >= 1000000) {
          throw StateError('The qada balance limit has been reached.');
        }
        final prayers = Map<QadaPrayer, QadaPrayerProgress>.from(state.snapshot.prayers)
          ..[prayer] = QadaPrayerProgress(
            total: current.total + 1,
            completed: current.completed,
          );
        return _writeState(_QadaStoreState(
          snapshot: QadaSnapshot(prayers: prayers, events: state.snapshot.events),
          recordedMissedKeys: {...state.recordedMissedKeys, key},
          completedMissedKeys: state.completedMissedKeys,
        ));
      });

  Future<QadaSnapshot> completeRecordedMissed(
    QadaPrayer prayer, {
    DateTime? missedAt,
    DateTime? completedAt,
  }) =>
      _exclusive(() async {
        final state = _readState();
        final key = _missedEntryKey(prayer, missedAt ?? DateTime.now());
        if (!state.recordedMissedKeys.contains(key) ||
            state.completedMissedKeys.contains(key)) {
          return state.snapshot;
        }
        final current = state.snapshot.prayers[prayer]!;
        if (current.remaining == 0) return state.snapshot;
        final prayers = Map<QadaPrayer, QadaPrayerProgress>.from(state.snapshot.prayers)
          ..[prayer] = QadaPrayerProgress(
            total: current.total,
            completed: current.completed + 1,
          );
        final events = [
          QadaEvent(
            prayer: prayer,
            completedAt: (completedAt ?? DateTime.now()).toUtc(),
            sourceMissedKey: key,
          ),
          ...state.snapshot.events,
        ].take(100).toList();
        return _writeState(_QadaStoreState(
          snapshot: QadaSnapshot(prayers: prayers, events: events),
          recordedMissedKeys: state.recordedMissedKeys,
          completedMissedKeys: {...state.completedMissedKeys, key},
        ));
      });

  Future<QadaSnapshot> markCompleted(QadaPrayer prayer, {DateTime? completedAt}) =>
      _exclusive(() async {
        final state = _readState();
        final current = state.snapshot.prayers[prayer]!;
        if (current.remaining == 0) {
          throw StateError('No remaining prayers for this prayer.');
        }
        final todayKey = _missedEntryKey(prayer, DateTime.now());
        String? sourceKey;
        if (state.recordedMissedKeys.contains(todayKey) &&
            !state.completedMissedKeys.contains(todayKey)) {
          sourceKey = todayKey;
        } else {
          for (final key in state.recordedMissedKeys.toList().reversed) {
            if (key.endsWith(':${prayer.name}') &&
                !state.completedMissedKeys.contains(key)) {
              sourceKey = key;
              break;
            }
          }
        }
        final prayers = Map<QadaPrayer, QadaPrayerProgress>.from(state.snapshot.prayers)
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
          ...state.snapshot.events,
        ].take(100).toList();
        return _writeState(_QadaStoreState(
          snapshot: QadaSnapshot(prayers: prayers, events: events),
          recordedMissedKeys: state.recordedMissedKeys,
          completedMissedKeys: sourceKey == null
              ? state.completedMissedKeys
              : {...state.completedMissedKeys, sourceKey},
        ));
      });

  Future<QadaSnapshot> undoLast(QadaPrayer prayer) => _exclusive(() async {
        final state = _readState();
        final snapshot = state.snapshot;
        final index = snapshot.events.indexWhere((event) => event.prayer == prayer);
        if (index < 0) return snapshot;
        final current = snapshot.prayers[prayer]!;
        if (current.completed == 0) return snapshot;
        final updated = Map<QadaPrayer, QadaPrayerProgress>.from(snapshot.prayers)
          ..[prayer] = QadaPrayerProgress(
            total: current.total,
            completed: current.completed - 1,
          );
        final removedEvent = snapshot.events[index];
        final events = List<QadaEvent>.from(snapshot.events)..removeAt(index);
        final completedKeys = {...state.completedMissedKeys};
        final sourceKey = removedEvent.sourceMissedKey;
        if (sourceKey != null) completedKeys.remove(sourceKey);
        return _writeState(_QadaStoreState(
          snapshot: QadaSnapshot(prayers: updated, events: events),
          recordedMissedKeys: state.recordedMissedKeys,
          completedMissedKeys: completedKeys,
        ));
      });
}
