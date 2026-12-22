package com.aqim.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject
import java.util.Calendar

/**
 * Persists native pre-prayer alarms so they survive process death and reboot.
 *
 * Wall-clock fields are stored rather than only an epoch timestamp. Restoring
 * them through the current default timezone keeps the intended local prayer
 * clock time after a timezone change.
 */
object PrePrayerAlarmScheduler {
    private const val PREFERENCES = "aqim_native_pre_prayer_alarms"
    private const val DEFAULT_NOTIFICATION_ID = 7300

    fun schedule(
        context: Context,
        id: Int,
        timeMillis: Long,
        soundName: String,
        title: String,
        body: String
    ) {
        val trigger = Calendar.getInstance().apply { timeInMillis = timeMillis }
        scheduleAlarm(context, id, timeMillis, soundName, title, body)

        val record = JSONObject()
            .put("year", trigger.get(Calendar.YEAR))
            .put("month", trigger.get(Calendar.MONTH) + 1)
            .put("day", trigger.get(Calendar.DAY_OF_MONTH))
            .put("hour", trigger.get(Calendar.HOUR_OF_DAY))
            .put("minute", trigger.get(Calendar.MINUTE))
            .put("soundName", soundName)
            .put("title", title)
            .put("body", body)

        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .putString(id.toString(), record.toString())
            .apply()
    }

    fun cancel(context: Context, id: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = pendingIntent(context, id)
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .remove(id.toString())
            .apply()
    }

    fun restoreAll(context: Context) {
        val preferences =
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        val expiredOrInvalid = mutableListOf<String>()

        for ((key, raw) in preferences.all) {
            if (raw !is String) {
                expiredOrInvalid.add(key)
                continue
            }
            val id = key.toIntOrNull()
            if (id == null) {
                expiredOrInvalid.add(key)
                continue
            }

            try {
                val record = JSONObject(raw)
                val localTrigger = Calendar.getInstance().apply {
                    clear()
                    set(Calendar.YEAR, record.getInt("year"))
                    set(Calendar.MONTH, record.getInt("month") - 1)
                    set(Calendar.DAY_OF_MONTH, record.getInt("day"))
                    set(Calendar.HOUR_OF_DAY, record.getInt("hour"))
                    set(Calendar.MINUTE, record.getInt("minute"))
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                val triggerMillis = localTrigger.timeInMillis
                if (triggerMillis <= System.currentTimeMillis()) {
                    expiredOrInvalid.add(key)
                    cancelAlarm(context, id)
                } else {
                    scheduleAlarm(
                        context = context,
                        id = id,
                        timeMillis = triggerMillis,
                        soundName = record.getString("soundName"),
                        title = record.optString("title", "استعد للصلاة"),
                        body = record.optString("body", "حان وقت الاستعداد للصلاة.")
                    )
                }
            } catch (_: Exception) {
                expiredOrInvalid.add(key)
                cancelAlarm(context, id)
            }
        }

        if (expiredOrInvalid.isNotEmpty()) {
            val editor = preferences.edit()
            expiredOrInvalid.forEach { key -> editor.remove(key) }
            editor.apply()
        }
    }

    private fun scheduleAlarm(
        context: Context,
        id: Int,
        timeMillis: Long,
        soundName: String,
        title: String,
        body: String
    ) {
        if (timeMillis <= System.currentTimeMillis()) return

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, PrePrayerAlarmReceiver::class.java).apply {
            putExtra(PrePrayerAlarmReceiver.EXTRA_SOUND, soundName)
            putExtra(PrePrayerAlarmReceiver.EXTRA_TITLE, title)
            putExtra(PrePrayerAlarmReceiver.EXTRA_BODY, body)
            putExtra(PrePrayerAlarmReceiver.EXTRA_NOTIFICATION_ID, DEFAULT_NOTIFICATION_ID)
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                !alarmManager.canScheduleExactAlarms() -> {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    timeMillis,
                    pendingIntent
                )
            }
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.M -> {
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(timeMillis, pendingIntent),
                    pendingIntent
                )
            }
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT -> {
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, timeMillis, pendingIntent)
            }
            else -> alarmManager.set(AlarmManager.RTC_WAKEUP, timeMillis, pendingIntent)
        }
    }

    private fun cancelAlarm(context: Context, id: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = pendingIntent(context, id)
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    private fun pendingIntent(context: Context, id: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            id,
            Intent(context, PrePrayerAlarmReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
}
