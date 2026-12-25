import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/prayer.dart';
import '../navigation/nav_key.dart';
import '../screens/missed_prayer_response_screen.dart';
import '../screens/pre_prayer_screen.dart';
import '../screens/quran_screen.dart';
import '../screens/qada_prayer_screen.dart';
import 'religious_events_service.dart';
import 'offline_prayer_times_service.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();
  static const MethodChannel _nativeAdhanChannel =
      MethodChannel('aqim/pre_prayer_alarm');
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool notificationsPermissionGranted = false;
  bool exactAlarmPermissionGranted = false;
  bool notificationPolicyAccessGranted = false;
  Future<void>? _initFuture;
  String? _pendingNotificationPayload;

  static const _jumuahAlarmSound = 'alarm_jomoaa';
  static const _missedPrefix = 'missed:';
  static const _quranPrefix = 'quran:';
  static const _witrPrefix = 'witr:';
  static const _religiousPrefix = 'religious:';
  static const _stopAdhanAction = 'stop_adhan';
  static const _channelVersion = 'v14';
  static const _weeklySummaryId = 9001;
  static const _quranFajrId = 9002;
  static const _quranDhuhrId = 9003;
  static const _quranAsrId = 9004;
  static const _quranMaghribId = 9005;
  static const _witrId = 9010;
  static const _religiousBaseId = 9200;
  static const _qadaDailyReminderId = 9300;
  static const _qadaPrefix = 'qada:';

  Future<void> init() {
    if (_initialized) return Future.value();
    return _initFuture ??= _doInit();
  }

  Future<void> _doInit() async {
    try {
      tzdata.initializeTimeZones();
      try {
        final localTz = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(localTz));
      } catch (_) {}
      const androidInit =
          AndroidInitializationSettings('@drawable/ic_aqim_notification');
      await _plugin.initialize(
          settings: const InitializationSettings(android: androidInit),
          onDidReceiveNotificationResponse: _onNotificationTap);
      _initialized = true;
      await refreshPermissionStatus();
      try {
        final launchDetails = await _plugin.getNotificationAppLaunchDetails();
        if (launchDetails?.didNotificationLaunchApp ?? false) {
          final payload = launchDetails?.notificationResponse?.payload;
          if (payload != null && payload.isNotEmpty)
            _pendingNotificationPayload = payload;
        }
      } catch (_) {}
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _flushPendingNotificationTap());
    } catch (_) {
      _initialized = false;
      _initFuture = null;
      rethrow;
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<void> refreshPermissionStatus() async {
    final android = _android;
    if (android == null) return;
    notificationsPermissionGranted =
        await android.areNotificationsEnabled() ?? false;
    try {
      // Query the platform AlarmManager directly. This avoids plugin-specific
      // settings-intent failures on OEM Android builds.
      exactAlarmPermissionGranted =
          await _nativeAdhanChannel.invokeMethod<bool>(
                'canScheduleExactAlarms',
              ) ??
              false;
    } on PlatformException {
      try {
        exactAlarmPermissionGranted =
            await android.canScheduleExactNotifications() ?? false;
      } catch (_) {
        exactAlarmPermissionGranted = false;
      }
    } catch (_) {
      exactAlarmPermissionGranted = false;
    }
  }

  Future<bool> areNotificationsEnabled() async {
    await init();
    await refreshPermissionStatus();
    return notificationsPermissionGranted;
  }

  Future<bool> refreshExactAlarmPermission() async {
    await init();
    await refreshPermissionStatus();
    return exactAlarmPermissionGranted;
  }

  Future<bool> requestNotificationsPermission() async {
    await init();
    final android = _android;
    if (android == null) return false;
    final granted = await android.requestNotificationsPermission() ?? false;
    notificationsPermissionGranted = granted;
    return granted;
  }

  Future<bool> requestExactAlarmPermission() async {
    await init();
    try {
      // Use ACTION_REQUEST_SCHEDULE_EXACT_ALARM through our native channel.
      // The plugin's helper can throw on some OEM/Android combinations even
      // though Android exposes the system settings page.
      final opened = await _nativeAdhanChannel.invokeMethod<bool>(
            'requestExactAlarmPermission',
          ) ??
          false;
      await refreshPermissionStatus();
      return opened || exactAlarmPermissionGranted;
    } on PlatformException {
      await refreshPermissionStatus();
      return exactAlarmPermissionGranted;
    } catch (_) {
      await refreshPermissionStatus();
      return exactAlarmPermissionGranted;
    }
  }

  Future<bool> openAppNotificationSettings() async {
    await init();
    try {
      return await _nativeAdhanChannel.invokeMethod<bool>(
            'openAppNotificationSettings',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestNotificationPolicyAccess() async {
    await init();
    final android = _android;
    if (android == null) return false;
    try {
      final granted = await android.requestNotificationPolicyAccess() ?? false;
      notificationPolicyAccessGranted = granted;
      return granted;
    } catch (_) {
      return notificationPolicyAccessGranted;
    }
  }

  Future<bool> refreshNotificationPolicyAccess() async {
    await init();
    final android = _android;
    if (android == null) return false;
    try {
      notificationPolicyAccessGranted =
          await android.hasNotificationPolicyAccess() ?? false;
    } catch (_) {}
    return notificationPolicyAccessGranted;
  }

  Future<bool> refreshFullScreenIntentPermission() async {
    await init();
    try {
      return await _nativeAdhanChannel.invokeMethod<bool>(
            'canUseFullScreenIntent',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestFullScreenIntentPermission() async {
    await init();
    try {
      return await _nativeAdhanChannel.invokeMethod<bool>(
            'requestFullScreenIntentPermission',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  AndroidScheduleMode get _scheduleMode => exactAlarmPermissionGranted
      ? AndroidScheduleMode.alarmClock
      : AndroidScheduleMode.inexactAllowWhileIdle;
  int _idFor(Prayer prayer, int kind) => prayer.index * 10 + kind;

  Future<void> cancelMissedPrayer(Prayer prayer) async {
    if (!_initialized) return;
    await _plugin.cancel(id: _idFor(prayer, 1));
  }

  String _wakeAlarmSoundFor(Prayer p, DateTime prayerTime) {
    if (p == Prayer.dhuhr && prayerTime.weekday == DateTime.friday)
      return _jumuahAlarmSound;
    switch (p) {
      case Prayer.fajr:
        return 'alarm_fajr_3';
      case Prayer.dhuhr:
        return 'alarm_dhuhr';
      case Prayer.asr:
        return 'alarm_asr';
      case Prayer.maghrib:
        return 'alarm_maghrib';
      case Prayer.isha:
        return 'alarm_isha';
    }
  }

  DateTime _safeFallbackDate(DateTime scheduledDate) => scheduledDate;

  Future<void> _scheduleExact(
      {required int id,
      required String title,
      required String body,
      required DateTime scheduledDate,
      required NotificationDetails details,
      required String payload}) async {
    final safeDate = _safeFallbackDate(scheduledDate);
    if (!safeDate.isAfter(DateTime.now())) return;
    await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(safeDate, tz.local),
        notificationDetails: details,
        androidScheduleMode: _scheduleMode,
        payload: payload);
  }

  Future<void> scheduleAllForToday(Map<Prayer, DateTime> realTimes,
      {int beforeMinutes = 10,
      int afterMinutes = 20,
      bool adhanEnabled = true}) async {
    await init();
    if (!await areNotificationsEnabled())
      throw StateError('NOTIFICATIONS_PERMISSION_REQUIRED');
    // Exact alarms are a user-granted special access on modern Android.
    // Never open system settings from a routine schedule refresh. The user
    // can opt in from Settings; otherwise use inexactAllowWhileIdle safely.
    await refreshExactAlarmPermission();
    await refreshNotificationPolicyAccess();

    // The dedicated native alarm is the only scheduler for real Adhan audio.
    // Clear it before every rebuild so changed settings cannot leave stale alarms.
    await _nativeAdhanChannel.invokeMethod('cancelAllAdhanAlarms');
    for (final id in <int>[0, 3, 4, 10, 20, 30, 40]) {
      await _nativeAdhanChannel.invokeMethod('cancel', <String, dynamic>{'id': id});
    }
    for (final id in <int>[0, 3, 4, 10, 20, 30, 40]) {
      await _nativeAdhanChannel
          .invokeMethod('cancel', <String, dynamic>{'id': id});
    }
    for (final prayer in Prayer.values) {
      await _plugin.cancel(id: _idFor(prayer, 0));
      await _plugin.cancel(id: _idFor(prayer, 1));
      await _plugin.cancel(id: _idFor(prayer, 2));
    }
    await _plugin.cancel(id: _idFor(Prayer.fajr, 3));
    await _plugin.cancel(id: _idFor(Prayer.fajr, 4));
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    final prePrayerEnabled = prefs.getBool('pre_prayer_enabled') ?? true;
    final selectedPrePrayers = (prefs.getStringList('pre_prayer_prayers') ??
            Prayer.values.map((p) => p.name).toList())
        .toSet();
    final missedCheckInEnabled =
        prefs.getBool('missed_checkin_enabled') ?? true;

    for (final entry in realTimes.entries) {
      final prayer = entry.key;
      final prayerTime = entry.value;
      final alarmTime = prayerTime.subtract(Duration(minutes: beforeMinutes));
      final missedTime = prayerTime.add(Duration(minutes: afterMinutes));
      final isJumuah =
          prayer == Prayer.dhuhr && prayerTime.weekday == DateTime.friday;
      if (prePrayerEnabled && selectedPrePrayers.contains(prayer.name)) {
        if (prayer == Prayer.fajr)
          await _scheduleFajrWakeAlarms(
              prayerTime: prayerTime, beforeMinutes: beforeMinutes, now: now);
        else if (alarmTime.isAfter(now))
          await _scheduleWakeAlarm(
              id: _idFor(prayer, 0),
              title: isJumuah
                  ? 'استعد لصلاة الجمعة'
                  : 'استعد لصلاة ${prayer.arabicName}',
              body: isJumuah
                  ? 'تبقّى $beforeMinutes دقيقة على صلاة الجمعة.'
                  : 'تبقّى $beforeMinutes دقيقة على ${prayer.arabicName}.',
              scheduledDate: alarmTime,
              soundName: _wakeAlarmSoundFor(prayer, prayerTime),
              payload: prayer.name);
      }
      if (adhanEnabled && prayerTime.isAfter(now))
        await _scheduleAdhan(
            prayer: prayer,
            id: _idFor(prayer, 2),
            title: isJumuah
                ? 'حان وقت صلاة الجمعة'
                : 'حان وقت ${prayer.arabicName}',
            body: 'حيّ على الصلاة، حيّ على الفلاح.',
            scheduledDate: prayerTime,
            payload: prayer.name);
      if (missedCheckInEnabled && missedTime.isAfter(now))
        await _scheduleCheckIn(
            id: _idFor(prayer, 1),
            title: isJumuah
                ? 'تذكير بصلاة الجمعة'
                : 'تذكير بصلاة ${prayer.arabicName}',
            body: 'هل أديتها؟ اضغط لتسجيل حالتها في أقم.',
            scheduledDate: missedTime,
            payload: '$_missedPrefix${prayer.name}');
    }
    final riwaya =
        prefs.getString('quran_last_riwaya') == 'warsh' ? 'warsh' : 'hafs';
    final savedPage = prefs.getInt('quran_resume_page_$riwaya') ??
        prefs.getInt('quran_next_page_$riwaya') ??
        prefs.getInt('quran_${riwaya}_page') ??
        1;
    await _scheduleQuranReminders(realTimes, savedPage);
    await _scheduleShafWitrReminder(realTimes[Prayer.isha]);
    await _scheduleReligiousEvents();
    await _scheduleTomorrowSafety(realTimes, beforeMinutes, afterMinutes, adhanEnabled);
  }

  Future<void> _scheduleTomorrowSafety(Map<Prayer, DateTime> _, int beforeMinutes, int afterMinutes, bool adhanEnabled) async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('last_lat');
    final lng = prefs.getDouble('last_lng');
    if (lat == null || lng == null) return;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final tomorrowTimes = OfflinePrayerTimesService.calculateForDate(
      date: tomorrow, latitude: lat, longitude: lng);
    if (tomorrowTimes == null) return;

    const offset = 10000;
    final now = DateTime.now();
    final prePrayerEnabled = prefs.getBool('pre_prayer_enabled') ?? true;
    final selectedPrePrayers = (prefs.getStringList('pre_prayer_prayers') ??
            Prayer.values.map((p) => p.name).toList()).toSet();
    final missedCheckInEnabled =
        prefs.getBool('missed_checkin_enabled') ?? true;

    for (final entry in tomorrowTimes.entries) {
      final prayer = entry.key;
      final prayerTime = entry.value;
      final isJumuah =
          prayer == Prayer.dhuhr && prayerTime.weekday == DateTime.friday;
      final base = offset + prayer.index * 10;
      // Clear tomorrow's previous pre-prayer alarm in both scheduling paths
      // before applying the current opt-in and alert-mode preferences.
      await _nativeAdhanChannel.invokeMethod('cancel', <String, dynamic>{'id': base});
      await _plugin.cancel(id: base);
      // Clear stale tomorrow check-in and Adhan IDs before applying current
      // preferences, regardless of whether the replacement uses native audio
      // or a Flutter ringtone/vibration notification.
      await _plugin.cancel(id: base + 1);
      await _nativeAdhanChannel.invokeMethod(
        'cancelAdhan', <String, dynamic>{'id': base + 2});
      await _plugin.cancel(id: base + 2);
      if (prePrayerEnabled && selectedPrePrayers.contains(prayer.name)) {
        final alarmTime = prayerTime.subtract(Duration(minutes: beforeMinutes));
        if (alarmTime.isAfter(now)) {
          await _scheduleWakeAlarm(
            id: base,
            title: isJumuah ? 'استعد لصلاة الجمعة' : 'استعد لصلاة ${prayer.arabicName}',
            body: isJumuah
                ? 'تبقّى $beforeMinutes دقيقة على صلاة الجمعة.'
                : 'تبقّى $beforeMinutes دقيقة على ${prayer.arabicName}.',
            scheduledDate: alarmTime,
            soundName: _wakeAlarmSoundFor(prayer, prayerTime),
            payload: prayer.name);
        }
      }
      if (adhanEnabled && prayerTime.isAfter(now)) {
        await _scheduleAdhan(
          prayer: prayer, id: base + 2,
          title: isJumuah ? 'حان وقت صلاة الجمعة' : 'حان وقت ${prayer.arabicName}',
          body: 'حيّ على الصلاة، حيّ على الفلاح.',
          scheduledDate: prayerTime, payload: prayer.name);
      }
      final missedTime = prayerTime.add(Duration(minutes: afterMinutes));
      if (!missedCheckInEnabled) {
        await _plugin.cancel(id: base + 1);
      } else if (missedTime.isAfter(now)) {
        await _scheduleCheckIn(
          id: base + 1,
          title: isJumuah ? 'تذكير بصلاة الجمعة' : 'تذكير بصلاة ${prayer.arabicName}',
          body: 'هل أديتها؟ اضغط لتسجيل حالتها في أقم.',
          scheduledDate: missedTime,
          payload: '$_missedPrefix${prayer.name}');
      }
    }

    final riwaya =
        prefs.getString('quran_last_riwaya') == 'warsh' ? 'warsh' : 'hafs';
    final savedPage = prefs.getInt('quran_resume_page_${riwaya}') ??
        prefs.getInt('quran_next_page_${riwaya}') ??
        prefs.getInt('quran_${riwaya}_page') ?? 1;
    final quranSlots = <int, (DateTime?, String, String)>{
      offset + _quranFajrId: (
        tomorrowTimes[Prayer.fajr]?.add(const Duration(minutes: 15)),
        'قرآن الفجر — أقم', 'اجعل بعد الفجر وردًا ثابتًا من كتاب الله.'),
      offset + _quranDhuhrId: (
        tomorrowTimes[Prayer.dhuhr]?.add(const Duration(minutes: 30)),
        'ورد القرآن — وقت الظهر',
        'خذ دقائق هادئة لقراءة القرآن وأكمل من الصفحة $savedPage.'),
      offset + _quranAsrId: (
        tomorrowTimes[Prayer.asr]?.add(const Duration(minutes: 30)),
        'ورد القرآن — وقت العصر', 'تذكير لطيف لقراءة ما تيسر من القرآن غدًا.'),
      offset + _quranMaghribId: (
        tomorrowTimes[Prayer.maghrib]?.add(const Duration(minutes: 30)),
        'ورد القرآن — بعد المغرب', 'قبل أن ينتهي الغد، افتح القرآن وأكمل وردك.'),
    };
    for (final entry in quranSlots.entries) {
      await _plugin.cancel(id: entry.key);
      final scheduled = entry.value.$1;
      if (scheduled == null || !scheduled.isAfter(now)) continue;
      await _scheduleExact(
        id: entry.key, title: entry.value.$2, body: entry.value.$3,
        scheduledDate: scheduled, payload: '$_quranPrefix$savedPage',
        details: _reminderDetails(
          channelId: 'aqim_quran_reading_$_channelVersion',
          channelName: 'قراءة القرآن',
          description: 'تذكيرات يومية متفرقة لقراءة القرآن الكريم'));
    }
    await _plugin.cancel(id: offset + _witrId);
    final witr = tomorrowTimes[Prayer.isha]?.add(const Duration(minutes: 5));
    if (witr != null && witr.isAfter(now)) {
      await _scheduleExact(
        id: offset + _witrId, title: 'الشفع والوتر',
        body: 'بعد صلاة العشاء، حان وقت صلاة الشفع والوتر بإذن الله.',
        scheduledDate: witr,
        payload: '$_witrPrefix${witr.toIso8601String()}',
        details: _reminderDetails(
          channelId: 'aqim_witr_$_channelVersion',
          channelName: 'الشفع والوتر',
          description: 'تذكير بعد صلاة العشاء بخمس دقائق بصلاة الشفع والوتر'));
    }
  }

  Future<void> _scheduleReligiousEvents() async {
    final events =
        ReligiousEventsService.upcoming(from: DateTime.now(), years: 2);
    for (var i = 0; i < events.length; i++) {
      final event = events[i];
      final baseId = _religiousBaseId + i * 2;
      await _plugin.cancel(id: baseId);
      await _plugin.cancel(id: baseId + 1);
      final nightBefore =
          DateTime(event.date.year, event.date.month, event.date.day)
              .subtract(const Duration(days: 1))
              .add(const Duration(hours: 20));
      final morning =
          DateTime(event.date.year, event.date.month, event.date.day, 8);
      final qualifier = event.provisional ? ' (موعد متوقع)' : '';
      if (nightBefore.isAfter(DateTime.now()))
        await _scheduleExact(
            id: baseId,
            title: 'غدًا: ${event.title}$qualifier',
            body: 'غدًا ${event.hijri}. استعد لهذه المناسبة المباركة.',
            scheduledDate: nightBefore,
            payload: '$_religiousPrefix${event.id}:night',
            details: ReligiousEventsService.notificationDetails());
      if (morning.isAfter(DateTime.now()))
        await _scheduleExact(
            id: baseId + 1,
            title: 'اليوم: ${event.title}$qualifier',
            body: '${event.hijri}. تقبل الله طاعتكم وكل عام وأنتم بخير.',
            scheduledDate: morning,
            payload: '$_religiousPrefix${event.id}:morning',
            details: ReligiousEventsService.notificationDetails());
    }
  }

  NotificationDetails _alarmDetails(
          {required String channelId,
          required String channelName,
          required String channelDescription,
          String? soundName,
          required AndroidNotificationCategory category}) =>
      NotificationDetails(
          android: AndroidNotificationDetails(channelId, channelName,
              channelDescription: channelDescription,
              importance: Importance.max,
              priority: Priority.max,
              category: category,
              fullScreenIntent: true,
              playSound: soundName != null,
              sound: soundName == null
                  ? null
                  : RawResourceAndroidNotificationSound(soundName),
              audioAttributesUsage: AudioAttributesUsage.alarm,
              channelBypassDnd: notificationPolicyAccessGranted,
              enableVibration: true,
              visibility: NotificationVisibility.public));
  NotificationDetails _reminderDetails(
          {required String channelId,
          required String channelName,
          required String description}) =>
      NotificationDetails(
          android: AndroidNotificationDetails(channelId, channelName,
              channelDescription: description,
              importance: Importance.high,
              priority: Priority.high,
              category: AndroidNotificationCategory.reminder,
              playSound: true,
              enableVibration: true,
              visibility: NotificationVisibility.public));

  Future<void> _scheduleWakeAlarm(
      {required int id,
      required String title,
      required String body,
      required DateTime scheduledDate,
      required String soundName,
      required String payload}) async {
    final prefs = await SharedPreferences.getInstance();
    final mode = prefs.getString('pre_prayer_alert_mode') ?? 'alarm';
    if (mode == 'alarm') {
      if (!scheduledDate.isAfter(DateTime.now())) return;
      await _nativeAdhanChannel.invokeMethod('schedule', <String, dynamic>{
        'id': id,
        'timeMillis': scheduledDate.millisecondsSinceEpoch,
        'soundName': soundName,
        'title': title,
        'body': body,
      });
      return;
    }
    final details = NotificationDetails(
        android: AndroidNotificationDetails(
            'aqim_pre_prayer_${_channelVersion}_$mode', 'التنبيه قبل الصلاة',
            channelDescription: mode == 'ringtone'
                ? 'تنبيه قبل الصلاة برنة الهاتف'
                : 'تنبيه قبل الصلاة بالاهتزاز فقط',
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.alarm,
            fullScreenIntent: true,
            playSound: mode != 'vibrate',
            sound: null,
            audioAttributesUsage: AudioAttributesUsage.alarm,
            channelBypassDnd: notificationPolicyAccessGranted,
            enableVibration: true,
            visibility: NotificationVisibility.public));
    await _scheduleExact(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        payload: payload,
        details: details);
  }

  Future<void> _scheduleFajrWakeAlarms(
      {required DateTime prayerTime,
      required int beforeMinutes,
      required DateTime now}) async {
    if (beforeMinutes <= 0) return;
    final windowStart = prayerTime.subtract(Duration(minutes: beforeMinutes));
    final window = beforeMinutes;
    final offsets = <int>[0, window ~/ 2, window > 1 ? window - 1 : 0];
    final stages = <(int, String, String, int)>[
      (offsets[0], 'alarm_fajr_1', 'اقترب وقت الفجر', 0),
      (offsets[1], 'alarm_fajr_2', 'استعد لصلاة الفجر', 3),
      (offsets[2], 'alarm_fajr_3', 'حان الاستعداد الأخير لصلاة الفجر', 4)
    ];
    for (final stage in stages) {
      final scheduledDate = windowStart.add(Duration(minutes: stage.$1));
      if (!scheduledDate.isAfter(now) || !scheduledDate.isBefore(prayerTime))
        continue;
      final remaining = prayerTime.difference(scheduledDate).inMinutes;
      await _scheduleWakeAlarm(
          id: _idFor(Prayer.fajr, stage.$4),
          title: stage.$3,
          body:
              'تبقّى ${remaining.clamp(1, beforeMinutes)} دقيقة على صلاة الفجر.',
          scheduledDate: scheduledDate,
          soundName: stage.$2,
          payload: Prayer.fajr.name);
    }
  }

  Future<void> _scheduleAdhan(
      {required Prayer prayer,
      required int id,
      required String title,
      required String body,
      required DateTime scheduledDate,
      required String payload}) async {
    final prefs = await SharedPreferences.getInstance();
    final mode = prefs.getString('adhan_alert_mode') ?? 'adhan';

    if (mode != 'adhan') {
      if (mode == 'vibrate') {
        await _scheduleExact(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          payload: payload,
          details: const NotificationDetails(
            android: AndroidNotificationDetails(
              'aqim_adhan_v14_vibrate',
              'الأذان',
              channelDescription: 'تنبيه وقت الصلاة بالاهتزاز فقط',
              importance: Importance.max,
              priority: Priority.max,
              category: AndroidNotificationCategory.alarm,
              fullScreenIntent: true,
              playSound: false,
              enableVibration: true,
              visibility: NotificationVisibility.public,
            ),
          ),
        );
      } else {
        await _scheduleExact(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          payload: payload,
          details: _alarmDetails(
            channelId: 'aqim_adhan_v14_ringtone',
            channelName: 'الأذان',
            channelDescription: 'تنبيه وقت الصلاة برنة الهاتف',
            category: AndroidNotificationCategory.alarm,
          ),
        );
      }
      return;
    }

    final selectedSound = prayer == Prayer.fajr
        ? ((prefs.getString('adhan_fajr_sound') ?? 'azan-fajr') ==
                'azanfajrmadina'
            ? 'azan-Fajr-madina'
            : (prefs.getString('adhan_fajr_sound') ?? 'azan-fajr'))
        : (prefs.getString('adhan_sound') ?? 'azan_maroc_1');

    final safeDate = _safeFallbackDate(scheduledDate);
    if (!safeDate.isAfter(DateTime.now())) return;

    // Stage 1: actual prayer-time adhan has its own native receiver/service.
    // Stage 2: the native service ignores duplicate delivery while the same
    // adhan is already playing, preventing a restart from the beginning.
    await _nativeAdhanChannel.invokeMethod('cancelAdhan', {'id': id});
    await _nativeAdhanChannel.invokeMethod('scheduleAdhan', {
      'id': id,
      'timeMillis': safeDate.millisecondsSinceEpoch,
      'soundName': selectedSound,
      'title': title,
      'body': body,
      'notificationId': 10000 + id,
    });
  }

  Future<void> _scheduleCheckIn(
          {required int id,
          required String title,
          required String body,
          required DateTime scheduledDate,
          required String payload}) async =>
      _scheduleExact(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          payload: payload,
          details: _alarmDetails(
              channelId: 'aqim_missed_prayer_${_channelVersion}',
              channelName: 'تذكير الصلاة',
              channelDescription: 'تذكير بعد انتهاء وقت الصلاة',
              category: AndroidNotificationCategory.reminder));
  Future<void> _scheduleQuranReminders(
      Map<Prayer, DateTime> times, int page) async {
    final slots = <int, (DateTime?, String, String)>{
      _quranFajrId: (
        times[Prayer.fajr]?.add(const Duration(minutes: 15)),
        'قرآن الفجر — أقم',
        'اجعل بعد الفجر وردًا ثابتًا من كتاب الله.'
      ),
      _quranDhuhrId: (
        times[Prayer.dhuhr]?.add(const Duration(minutes: 30)),
        'ورد القرآن — وقت الظهر',
        'خذ دقائق هادئة لقراءة القرآن وأكمل من الصفحة $page.'
      ),
      _quranAsrId: (
        times[Prayer.asr]?.add(const Duration(minutes: 30)),
        'ورد القرآن — وقت العصر',
        'تذكير لطيف لقراءة ما تيسر من القرآن اليوم.'
      ),
      _quranMaghribId: (
        times[Prayer.maghrib]?.add(const Duration(minutes: 30)),
        'ورد القرآن — بعد المغرب',
        'قبل أن ينتهي اليوم، افتح القرآن وأكمل وردك.'
      )
    };
    for (final entry in slots.entries) {
      await _plugin.cancel(id: entry.key);
      final scheduled = entry.value.$1;
      if (scheduled == null || !scheduled.isAfter(DateTime.now())) continue;
      await _scheduleExact(
          id: entry.key,
          title: entry.value.$2,
          body: entry.value.$3,
          scheduledDate: scheduled,
          payload: '$_quranPrefix$page',
          details: _reminderDetails(
              channelId: 'aqim_quran_reading_${_channelVersion}',
              channelName: 'قراءة القرآن',
              description: 'تذكيرات يومية متفرقة لقراءة القرآن الكريم'));
    }
  }

  Future<void> _scheduleShafWitrReminder(DateTime? isha) async {
    await _plugin.cancel(id: _witrId);
    if (isha == null) return;
    final scheduled = isha.add(const Duration(minutes: 5));
    if (!scheduled.isAfter(DateTime.now())) return;
    await _scheduleExact(
        id: _witrId,
        title: 'الشفع والوتر',
        body: 'بعد صلاة العشاء، حان وقت صلاة الشفع والوتر بإذن الله.',
        scheduledDate: scheduled,
        payload: '$_witrPrefix${isha.toIso8601String()}',
        details: _reminderDetails(
            channelId: 'aqim_witr_${_channelVersion}',
            channelName: 'الشفع والوتر',
            description:
                'تذكير بعد صلاة العشاء بخمس دقائق بصلاة الشفع والوتر'));
  }

  /// Schedules one gentle, user-selected daily qada reminder.
  /// Inexact delivery is intentional: this is a routine reminder, not an alarm,
  /// so it must not request Android's special exact-alarm access.
  Future<void> scheduleQadaDailyReminder({
    required int hour,
    required int minute,
    bool skipToday = false,
  }) async {
    await init();
    await _plugin.cancel(id: _qadaDailyReminderId);
    await refreshPermissionStatus();
    if (!notificationsPermissionGranted) {
      throw StateError('NOTIFICATIONS_PERMISSION_REQUIRED');
    }
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw ArgumentError('Qada reminder time must be a valid local time.');
    }

    final now = tz.TZDateTime.now(tz.local);
    var first = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (skipToday || !first.isAfter(now)) {
      first = first.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: _qadaDailyReminderId,
      title: 'تذكير لطيف بخطة القضاء',
      body: 'إن كان وقتك مناسباً، يمكنك إتمام ما اخترته من صلوات القضاء.',
      scheduledDate: first,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'aqim_qada_daily_v1',
          'تذكير خطة القضاء',
          channelDescription: 'تذكير يومي اختياري بوقت يحدده المستخدم',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          category: AndroidNotificationCategory.reminder,
          playSound: false,
          enableVibration: false,
          visibility: NotificationVisibility.private,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: '$_qadaPrefix' 'daily',
    );
  }

  Future<void> cancelQadaDailyReminder() async {
    await init();
    await _plugin.cancel(id: _qadaDailyReminderId);
  }

  Future<void> scheduleWeeklySummary(String text) async {
    await init();
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, 20);
    while (scheduled.weekday != DateTime.sunday || !scheduled.isAfter(now))
      scheduled = scheduled.add(const Duration(days: 1));
    await _plugin.cancel(id: _weeklySummaryId);
    await _plugin.zonedSchedule(
        id: _weeklySummaryId,
        title: 'ملخص أسبوع أقم',
        body: text,
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
                'aqim_weekly_summary_v1', 'ملخص أسبوع أقم',
                channelDescription: 'ملخص أسبوعي لتقدم الصلاة',
                importance: Importance.defaultImportance,
                priority: Priority.defaultPriority,
                category: AndroidNotificationCategory.reminder,
                playSound: true)),
        androidScheduleMode: _scheduleMode,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: 'weekly_summary');
  }

  Future<void> stopCurrentAdhan() async {
    await init();
    // Stop both possible delivery modes: native full Adhan playback and the
    // notification used by ringtone/vibrate modes. This is intentionally only
    // an emergency stop; it does not modify any sound selection preference.
    try {
      await _nativeAdhanChannel.invokeMethod('stopAdhanPlayback');
    } catch (_) {}
    for (final prayer in Prayer.values) {
      try {
        await _plugin.cancel(id: _idFor(prayer, 2));
      } catch (_) {}
    }
  }

  Future<void> _onNotificationTap(NotificationResponse response) async {
    final payload = response.payload ?? '';
    if (response.actionId == _stopAdhanAction) {
      await stopCurrentAdhan();
      return;
    }
    final isPrayerNotification =
        payload.isNotEmpty && Prayer.values.any((p) => p.name == payload);
    if (isPrayerNotification && response.id != null)
      await _plugin.cancel(id: response.id!);
    _pendingNotificationPayload = payload;
    await _flushPendingNotificationTap();
  }

  Future<void> _flushPendingNotificationTap() async {
    final payload = _pendingNotificationPayload;
    if (payload == null || payload.isEmpty) return;
    final context = rootNavigatorKey.currentState?.context;
    if (context == null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _flushPendingNotificationTap());
      return;
    }
    _pendingNotificationPayload = null;
    if (payload.startsWith(_missedPrefix)) {
      final name = payload.substring(_missedPrefix.length);
      final prayer = Prayer.values.where((p) => p.name == name).firstOrNull;
      if (prayer != null)
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => MissedPrayerResponseScreen(prayer: prayer)));
    } else if (payload == '$_qadaPrefix' 'daily') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const QadaPrayerScreen()),
      );
    } else if (payload.startsWith(_quranPrefix)) {
      final page = int.tryParse(payload.substring(_quranPrefix.length));
      if (page != null)
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => QuranScreen(initialPage: page)));
    } else if (payload.startsWith(_witrPrefix))
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PrePrayerScreen(prayer: Prayer.isha)));
    else if (payload.isNotEmpty &&
        !payload.startsWith(_religiousPrefix) &&
        payload != 'weekly_summary') {
      final prayer = Prayer.values.where((p) => p.name == payload).firstOrNull;
      if (prayer != null)
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => PrePrayerScreen(prayer: prayer)));
    }
  }
}
