package com.aqim.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.math.PI
import kotlin.math.acos
import kotlin.math.atan
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.sin
import kotlin.math.tan
import kotlin.math.roundToInt

/** Native Adhan scheduler. Keeps prayer-time alarms independent of Flutter process state. */
object AdhanAlarmScheduler {
    private const val PREFS = "aqim_native_adhan_alarms"
    private const val KEY_PREFIX = "alarm_"
    private const val KEY_ID = "id"
    private const val KEY_TIME = "time"
    private const val KEY_SOUND = "sound"
    private const val KEY_TITLE = "title"
    private const val KEY_BODY = "body"
    private const val KEY_NOTIFICATION_ID = "notification_id"
    private const val KEY_DATE = "date"
    private const val KEY_TZ_OFFSET = "tz_offset"
    private const val KEY_ENABLED = "enabled"
    private const val MAINTENANCE_EVENING_REQUEST_CODE = 90001
    private const val MAINTENANCE_MORNING_REQUEST_CODE = 90002
    private const val PRE_MIDNIGHT_REFRESH_HOUR = 23
    private const val PRE_MIDNIGHT_REFRESH_MINUTE = 45
    private const val MAX_PRAYERS = 5
    private const val TOMORROW_ID_OFFSET = 10000
    private const val ALADHAN_METHOD = 21

    private val prayerIds = intArrayOf(2, 12, 22, 32, 42)
    private val prayerKeys = arrayOf("Fajr", "Dhuhr", "Asr", "Maghrib", "Isha")
    private val prayerNames = arrayOf("الفجر", "الظهر", "العصر", "المغرب", "العشاء")
    private val fallbackSounds = arrayOf(
        "azan-fajr",
        "azan_maroc_1",
        "azan_maroc_1",
        "azan_maroc_1",
        "azan_maroc_1"
    )

    private fun dateString(timeMillis: Long): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
            timeZone = TimeZone.getDefault()
        }.format(Date(timeMillis))

    fun persist(
        context: Context,
        id: Int,
        timeMillis: Long,
        soundName: String,
        title: String,
        body: String,
        notificationId: Int
    ) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        prefs.edit()
            .putInt(KEY_PREFIX + id + KEY_ID, id)
            .putLong(KEY_PREFIX + id + KEY_TIME, timeMillis)
            .putString(KEY_PREFIX + id + KEY_SOUND, soundName.trim())
            .putString(KEY_PREFIX + id + KEY_TITLE, title)
            .putString(KEY_PREFIX + id + KEY_BODY, body)
            .putInt(KEY_PREFIX + id + KEY_NOTIFICATION_ID, notificationId)
            .putString(KEY_PREFIX + id + KEY_DATE, dateString(timeMillis))
            .putInt(KEY_PREFIX + id + KEY_TZ_OFFSET, TimeZone.getDefault().getOffset(timeMillis))
            .putBoolean(KEY_ENABLED, true)
            .apply()
        scheduleMaintenance(context)
    }

    fun remove(context: Context, id: Int) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .remove(KEY_PREFIX + id + KEY_ID)
            .remove(KEY_PREFIX + id + KEY_TIME)
            .remove(KEY_PREFIX + id + KEY_SOUND)
            .remove(KEY_PREFIX + id + KEY_TITLE)
            .remove(KEY_PREFIX + id + KEY_BODY)
            .remove(KEY_PREFIX + id + KEY_NOTIFICATION_ID)
            .remove(KEY_PREFIX + id + KEY_DATE)
            .remove(KEY_PREFIX + id + KEY_TZ_OFFSET)
            .apply()
    }

    fun clearAll(context: Context) {
        cancelAllStoredAlarms(context)
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear().apply()
        cancelMaintenance(context)
    }

    fun requestReschedule(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return
        rescheduleStored(context)
        refreshCurrentAndTomorrowAsync(context)
    }

    /** Used for TIME_SET/TIMEZONE_CHANGED: refresh before replacing valid stored alarms. */
    fun requestSystemTimeReschedule(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return

        // Restore valid alarms first, then refresh both local calendar dates.
        // Keep the previous schedules until a complete replacement response arrives.
        rescheduleStored(context)
        refreshCurrentAndTomorrowAsync(context)
    }

    /**
     * Keep two independent maintenance opportunities every day:
     * - 23:45 prepares tomorrow before the date rolls over.
     * - 00:05 refreshes today's schedule as a second recovery attempt.
     *
     * This avoids making the whole day dependent on one network/API attempt at 00:05.
     */
    fun scheduleMaintenance(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        val eveningCalendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, PRE_MIDNIGHT_REFRESH_HOUR)
            set(Calendar.MINUTE, PRE_MIDNIGHT_REFRESH_MINUTE)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
        }
        scheduleMaintenanceAlarm(
            context,
            alarmManager,
            MAINTENANCE_EVENING_REQUEST_CODE,
            eveningCalendar.timeInMillis
        )

        val morningCalendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 5)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
        }
        scheduleMaintenanceAlarm(
            context,
            alarmManager,
            MAINTENANCE_MORNING_REQUEST_CODE,
            morningCalendar.timeInMillis
        )
    }

    private fun scheduleMaintenanceAlarm(
        context: Context,
        alarmManager: AlarmManager,
        requestCode: Int,
        timeMillis: Long
    ) {
        val intent = Intent(context, AdhanAlarmReceiver::class.java).apply {
            action = AdhanAlarmReceiver.ACTION_DAILY_MAINTENANCE
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        scheduleAlarm(context, alarmManager, timeMillis, pendingIntent)
    }

    private fun cancelMaintenance(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (requestCode in intArrayOf(
            MAINTENANCE_EVENING_REQUEST_CODE,
            MAINTENANCE_MORNING_REQUEST_CODE
        )) {
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                requestCode,
                Intent(context, AdhanAlarmReceiver::class.java).apply {
                    action = AdhanAlarmReceiver.ACTION_DAILY_MAINTENANCE
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
    }

    fun refreshCurrentAndTomorrowAsync(context: Context) {
        Thread {
            try {
                val today = Calendar.getInstance()
                val tomorrow = Calendar.getInstance().apply {
                    add(Calendar.DAY_OF_YEAR, 1)
                }
                refreshForDate(context, today)
                refreshForDate(context, tomorrow)
            } catch (_: Exception) {
                scheduleMaintenance(context)
            }
        }.start()
    }

    fun refreshCurrentDayAsync(context: Context) {
        Thread {
            try {
                val target = Calendar.getInstance()
                if (isPreMidnightWindow(target)) {
                    target.add(Calendar.DAY_OF_YEAR, 1)
                }
                refreshForDate(context, target)
            } catch (_: Exception) {
                scheduleMaintenance(context)
            }
        }.start()
    }

    private fun isPreMidnightWindow(calendar: Calendar): Boolean =
        calendar.get(Calendar.HOUR_OF_DAY) >= PRE_MIDNIGHT_REFRESH_HOUR &&
            (calendar.get(Calendar.HOUR_OF_DAY) > PRE_MIDNIGHT_REFRESH_HOUR ||
                calendar.get(Calendar.MINUTE) >= PRE_MIDNIGHT_REFRESH_MINUTE)

    private data class SunPosition(
        val declination: Double,
        val equationOfTime: Double
    )

    private fun degrees(value: Double): Double = value * PI / 180.0
    private fun radians(value: Double): Double = value * 180.0 / PI

    private fun fixAngle(value: Double): Double {
        val normalized = value - 360.0 * floor(value / 360.0)
        return if (normalized < 0.0) normalized + 360.0 else normalized
    }

    private fun fixHour(value: Double): Double {
        val normalized = value - 24.0 * floor(value / 24.0)
        return if (normalized < 0.0) normalized + 24.0 else normalized
    }

    private fun julianDate(year: Int, month: Int, day: Int): Double {
        var adjustedYear = year
        var adjustedMonth = month
        if (adjustedMonth <= 2) {
            adjustedYear -= 1
            adjustedMonth += 12
        }
        val century = floor(adjustedYear / 100.0)
        val correction = 2.0 - century + floor(century / 4.0)
        return floor(365.25 * (adjustedYear + 4716)) +
            floor(30.6001 * (adjustedMonth + 1)) +
            day + correction - 1524.5
    }

    private fun sunPosition(julianDay: Double): SunPosition {
        val days = julianDay - 2451545.0
        val meanAnomaly = fixAngle(357.529 + 0.98560028 * days)
        val meanLongitude = fixAngle(280.459 + 0.98564736 * days)
        val eclipticLongitude = fixAngle(
            meanLongitude +
                1.915 * kotlin.math.sin(degrees(meanAnomaly)) +
                0.020 * kotlin.math.sin(degrees(2.0 * meanAnomaly))
        )
        val obliquity = 23.439 - 0.00000036 * days
        var rightAscension = radians(
            kotlin.math.atan2(
                kotlin.math.cos(degrees(obliquity)) *
                    kotlin.math.sin(degrees(eclipticLongitude)),
                kotlin.math.cos(degrees(eclipticLongitude))
            )
        ) / 15.0
        rightAscension = fixHour(rightAscension)
        val equationOfTime = meanLongitude / 15.0 - rightAscension
        val declination = radians(
            kotlin.math.asin(
                kotlin.math.sin(degrees(obliquity)) *
                    kotlin.math.sin(degrees(eclipticLongitude))
            )
        )
        return SunPosition(declination, equationOfTime)
    }

    private fun prayerHourAngle(
        angle: Double,
        latitude: Double,
        declination: Double
    ): Double? {
        val numerator = -kotlin.math.sin(degrees(angle)) -
            kotlin.math.sin(degrees(latitude)) *
            kotlin.math.sin(degrees(declination))
        val denominator = kotlin.math.cos(degrees(latitude)) *
            kotlin.math.cos(degrees(declination))
        val term = numerator / denominator
        if (term.isNaN()) return null
        return radians(acos(term.coerceIn(-1.0, 1.0))) / 15.0
    }

    private fun asrHourAngle(latitude: Double, declination: Double): Double? {
        val angle = -radians(
            atan(
                1.0 / (
                    1.0 + kotlin.math.tan(
                        degrees(kotlin.math.abs(latitude - declination))
                    )
                )
            )
        )
        return prayerHourAngle(angle, latitude, declination)
    }

    /**
     * Offline fallback mirrors OfflinePrayerTimesService: Morocco Fajr 19°,
     * Isha 17°, standard Asr shadow, sunset 0.833°, and the target date's
     * local-noon timezone offset. This keeps the native next-day scheduler
     * working after the app is closed and connectivity is lost.
     */
    private fun calculateOfflinePrayerTimings(
        date: Calendar,
        latitude: Double,
        longitude: Double
    ): JSONObject? {
        if (
            !latitude.isFinite() || !longitude.isFinite() ||
            latitude !in -90.0..90.0 || longitude !in -180.0..180.0
        ) return null

        val year = date.get(Calendar.YEAR)
        val month = date.get(Calendar.MONTH) + 1
        val day = date.get(Calendar.DAY_OF_MONTH)
        val sun = sunPosition(julianDate(year, month, day))
        val localNoon = (date.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, 12)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val timezoneHours =
            TimeZone.getDefault().getOffset(localNoon.timeInMillis) / 3600000.0
        val dhuhr = 12.0 + timezoneHours - longitude / 15.0 -
            sun.equationOfTime
        val fajr = prayerHourAngle(19.0, latitude, sun.declination)
            ?: return null
        val isha = prayerHourAngle(17.0, latitude, sun.declination)
            ?: return null
        val maghrib = prayerHourAngle(0.833, latitude, sun.declination)
            ?: return null
        val asr = asrHourAngle(latitude, sun.declination) ?: return null

        fun formatted(hours: Double): String {
            val totalMinutes = (fixHour(hours) * 60.0).roundToInt()
            val minuteOfDay = ((totalMinutes % 1440) + 1440) % 1440
            return String.format(
                Locale.US,
                "%02d:%02d",
                minuteOfDay / 60,
                minuteOfDay % 60
            )
        }

        return JSONObject()
            .put("Fajr", formatted(dhuhr - fajr))
            .put("Dhuhr", formatted(dhuhr))
            .put("Asr", formatted(dhuhr + asr))
            .put("Maghrib", formatted(dhuhr + maghrib))
            .put("Isha", formatted(dhuhr + isha))
    }

    private fun fetchApiTimings(url: URL): JSONObject? {
        var connection: HttpURLConnection? = null
        return try {
            val active = url.openConnection() as HttpURLConnection
            connection = active
            active.connectTimeout = 10000
            active.readTimeout = 10000
            active.requestMethod = "GET"
            if (active.responseCode !in 200..299) {
                null
            } else {
                val response = active.inputStream.bufferedReader().use { it.readText() }
                JSONObject(response).getJSONObject("data").getJSONObject("timings")
            }
        } catch (_: Exception) {
            null
        } finally {
            connection?.disconnect()
        }
    }

    private fun hasCompletePrayerTimings(timings: JSONObject): Boolean =
        prayerKeys.all { key ->
            val parts = timings.optString(key).substringBefore(" ").split(":")
            if (parts.size < 2) {
                false
            } else {
                val hour = parts[0].toIntOrNull()
                val minute = parts[1].toIntOrNull()
                hour != null && minute != null &&
                    hour in 0..23 && minute in 0..59
            }
        }

    private fun refreshForDate(context: Context, calendar: Calendar) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return

        val locationPrefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val lat = readDouble(locationPrefs, "flutter.last_lat", "last_lat")
        val lng = readDouble(locationPrefs, "flutter.last_lng", "last_lng")
        if (lat == null || lng == null) {
            scheduleMaintenance(context)
            return
        }
        val date = SimpleDateFormat("dd-MM-yyyy", Locale.US).apply {
            timeZone = TimeZone.getDefault()
        }.format(calendar.time)
        val url = URL(
            "https://api.aladhan.com/v1/timings/$date?latitude=$lat&longitude=$lng&method=$ALADHAN_METHOD"
        )
        try {
            // Prefer AlAdhan when a complete response is available. A timeout,
            // network loss, or malformed response falls back to the same local
            // Morocco calculation used by Flutter.
            val timings = fetchApiTimings(url)
                ?.takeIf(::hasCompletePrayerTimings)
                ?: calculateOfflinePrayerTimings(calendar, lat, lng)
                ?: return
            val now = System.currentTimeMillis()
            val targetDate = dateString(calendar.timeInMillis)
            val todayDate = dateString(now)
            val isTomorrow = targetDate != todayDate
            // Preserve user-selected sounds and keep current-day and next-day
            // alarms in separate request-code ranges.
            val savedSounds = prayerIds.associateWith { id ->
                prefs.getString(KEY_PREFIX + id + KEY_SOUND, null)?.trim()
            }
            val newAlarms = mutableListOf<AlarmData>()
            var validTimingCount = 0

            for (i in 0 until MAX_PRAYERS) {
                val timeText = timings.optString(prayerKeys[i]).substringBefore(" ")
                val parts = timeText.split(":")
                if (parts.size < 2) continue
                val hour = parts[0].toIntOrNull() ?: continue
                val minute = parts[1].toIntOrNull() ?: continue
                if (hour !in 0..23 || minute !in 0..59) continue
                validTimingCount++

                val prayerCalendar = calendar.clone() as Calendar
                prayerCalendar.set(Calendar.HOUR_OF_DAY, hour)
                prayerCalendar.set(Calendar.MINUTE, minute)
                prayerCalendar.set(Calendar.SECOND, 0)
                prayerCalendar.set(Calendar.MILLISECOND, 0)
                val timeMillis = prayerCalendar.timeInMillis
                if (timeMillis <= now) continue

                val primaryId = prayerIds[i]
                val id = if (isTomorrow) TOMORROW_ID_OFFSET + primaryId else primaryId
                val prefix = KEY_PREFIX + id
                val savedSound = savedSounds[primaryId]
                val sound = savedSound.takeUnless { it.isNullOrBlank() } ?: fallbackSounds[i]
                val title = if (
                    i == 1 && prayerCalendar.get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY
                ) {
                    "حان وقت صلاة الجمعة"
                } else {
                    "حان وقت ${prayerNames[i]}"
                }
                val body = "حيّ على الصلاة، حيّ على الفلاح."
                val notificationId = prefs.getInt(
                    prefix + KEY_NOTIFICATION_ID,
                    10000 + id
                )
                newAlarms += AlarmData(id, timeMillis, sound, title, body, notificationId)
            }

            // Never replace a complete stored schedule with a partial API response.
            // A missing or malformed prayer time must not silently remove that prayer's
            // already scheduled alarm. The next maintenance cycle will retry.
            if (validTimingCount != MAX_PRAYERS) return

            // Replace only this local calendar date. Today's refresh must not erase
            // tomorrow's offline safety alarms (and vice versa).
            cancelStoredAlarmsForDate(context, targetDate)
            for (alarm in newAlarms) {
                persist(
                    context,
                    alarm.id,
                    alarm.timeMillis,
                    alarm.sound,
                    alarm.title,
                    alarm.body,
                    alarm.notificationId
                )
                scheduleNativeAlarm(
                    context,
                    alarm.id,
                    alarm.timeMillis,
                    alarm.sound,
                    alarm.title,
                    alarm.body,
                    alarm.notificationId
                )
            }
        } finally {
            scheduleMaintenance(context)
        }
    }

    private data class AlarmData(
        val id: Int,
        val timeMillis: Long,
        val sound: String,
        val title: String,
        val body: String,
        val notificationId: Int
    )

    private fun readDouble(
        prefs: android.content.SharedPreferences,
        primary: String,
        fallback: String
    ): Double? {
        val value = prefs.all[primary] ?: prefs.all[fallback]
        return when (value) {
            is Float -> value.toDouble()
            is Double -> value
            is Long -> value.toDouble()
            is Int -> value.toDouble()
            is String -> value.toDoubleOrNull()
            else -> null
        }
    }

    private fun scheduleNativeAlarm(
        context: Context,
        id: Int,
        timeMillis: Long,
        soundName: String,
        title: String,
        body: String,
        notificationId: Int
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AdhanAlarmReceiver::class.java).apply {
            putExtra(AdhanAlarmReceiver.EXTRA_SOUND, soundName.trim())
            putExtra(AdhanAlarmReceiver.EXTRA_TITLE, title)
            putExtra(AdhanAlarmReceiver.EXTRA_BODY, body)
            putExtra(AdhanAlarmReceiver.EXTRA_NOTIFICATION_ID, notificationId)
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        scheduleAlarm(context, alarmManager, timeMillis, pendingIntent)
    }

    private fun scheduleAlarm(
        context: Context,
        alarmManager: AlarmManager,
        timeMillis: Long,
        pendingIntent: PendingIntent
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()) {
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(timeMillis, pendingIntent),
                    pendingIntent
                )
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    timeMillis,
                    pendingIntent
                )
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, timeMillis, pendingIntent)
            }
        } else {
            alarmManager.set(AlarmManager.RTC_WAKEUP, timeMillis, pendingIntent)
        }
    }

    private fun cancelAlarm(context: Context, id: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            id,
            Intent(context, AdhanAlarmReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    private fun storedAlarmIds(
        prefs: android.content.SharedPreferences
    ): Set<Int> {
        return prefs.all.keys.mapNotNull { key ->
            if (!key.startsWith(KEY_PREFIX) || !key.endsWith(KEY_ID)) {
                null
            } else {
                key.removePrefix(KEY_PREFIX).removeSuffix(KEY_ID).toIntOrNull()
            }
        }.toSet()
    }

    private fun cancelStoredAlarmsForDate(context: Context, targetDate: String) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val ids = storedAlarmIds(prefs).filter { id ->
            prefs.getString(KEY_PREFIX + id + KEY_DATE, null) == targetDate
        }
        for (id in ids) {
            cancelAlarm(context, id)
        }
        val editor = prefs.edit()
        for (id in ids) {
            val prefix = KEY_PREFIX + id
            for (key in prefs.all.keys) {
                if (key.startsWith(prefix)) editor.remove(key)
            }
        }
        editor.apply()
    }

    private fun cancelAllStoredAlarms(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        for (id in storedAlarmIds(prefs)) {
            cancelAlarm(context, id)
        }
        // Keep KEY_ENABLED so the daily maintenance schedule remains active.
        val editor = prefs.edit()
        for (key in prefs.all.keys) {
            if (key.startsWith(KEY_PREFIX)) editor.remove(key)
        }
        editor.apply()
    }

    fun rescheduleStored(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return

        val now = System.currentTimeMillis()
        val currentDate = dateString(now)
        val tomorrowCalendar = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
        }
        val tomorrowDate = dateString(tomorrowCalendar.timeInMillis)
        var restored = 0

        // Restore both today's primary alarms and tomorrow's offline safety
        // alarms after reboot. Compare the stored offset at the alarm's own
        // timestamp so a timezone/DST boundary does not discard tomorrow's set.
        for (id in storedAlarmIds(prefs)) {
            val prefix = KEY_PREFIX + id
            val time = prefs.getLong(prefix + KEY_TIME, 0L)
            val sound = prefs.getString(prefix + KEY_SOUND, null)?.trim()
            val storedDate = prefs.getString(prefix + KEY_DATE, null)
            val storedOffset = prefs.getInt(prefix + KEY_TZ_OFFSET, Int.MIN_VALUE)
            val expectedOffset = if (time > 0L) {
                TimeZone.getDefault().getOffset(time)
            } else {
                Int.MIN_VALUE
            }

            if (
                time > now &&
                !sound.isNullOrBlank() &&
                (storedDate == currentDate || storedDate == tomorrowDate) &&
                storedOffset == expectedOffset
            ) {
                scheduleNativeAlarm(
                    context,
                    id,
                    time,
                    sound,
                    prefs.getString(prefix + KEY_TITLE, "حان وقت الصلاة")
                        ?: "حان وقت الصلاة",
                    prefs.getString(prefix + KEY_BODY, "حيّ على الصلاة، حيّ على الفلاح.")
                        ?: "حيّ على الصلاة، حيّ على الفلاح.",
                    prefs.getInt(prefix + KEY_NOTIFICATION_ID, 10000 + id)
                )
                restored++
            } else {
                cancelAlarm(context, id)
            }
        }
        if (restored > 0) scheduleMaintenance(context) else cancelMaintenance(context)
    }
}
