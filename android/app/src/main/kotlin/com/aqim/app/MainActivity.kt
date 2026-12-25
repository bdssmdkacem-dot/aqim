package com.aqim.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.NotificationManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val batteryChannel = "aqim/battery"
    private val prePrayerAlarmChannel = "aqim/pre_prayer_alarm"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, batteryChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "isIgnoringBatteryOptimizations" -> result.success(isIgnoringBatteryOptimizations())
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBatteryOptimizations()
                    result.success(true)
                }
                "openBatterySettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            startActivity(Intent(Settings.ACTION_SETTINGS))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, prePrayerAlarmChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "canScheduleExactAlarms" -> {
                    val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        getSystemService(AlarmManager::class.java)?.canScheduleExactAlarms() ?: false
                    } else true
                    result.success(allowed)
                }
                "requestExactAlarmPermission" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                        (getSystemService(AlarmManager::class.java)?.canScheduleExactAlarms() == true)) {
                        result.success(true)
                    } else {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                    data = Uri.parse("package:$packageName")
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            try {
                                startActivity(
                                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                        data = Uri.parse("package:$packageName")
                                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                    }
                                )
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }
                }
                "openAppNotificationSettings" -> {
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                        }
                        startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                    data = Uri.parse("package:$packageName")
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }
                "canUseFullScreenIntent" -> {
                    val allowed = if (Build.VERSION.SDK_INT >= 34) {
                        getSystemService(NotificationManager::class.java)
                            ?.canUseFullScreenIntent() ?: false
                    } else {
                        true
                    }
                    result.success(allowed)
                }
                "requestFullScreenIntentPermission" -> {
                    if (Build.VERSION.SDK_INT < 34) {
                        result.success(true)
                    } else {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }
                "schedule" -> {
                    val id = call.argument<Int>("id") ?: return@setMethodCallHandler result.error("ARG", "Missing id", null)
                    val timeMillis = call.argument<Long>("timeMillis") ?: return@setMethodCallHandler result.error("ARG", "Missing timeMillis", null)
                    val soundName = call.argument<String>("soundName") ?: return@setMethodCallHandler result.error("ARG", "Missing soundName", null)
                    schedulePrePrayerAlarm(id, timeMillis, soundName, call.argument<String>("title") ?: "استعد للصلاة", call.argument<String>("body") ?: "حان وقت الاستعداد للصلاة.")
                    result.success(true)
                }
                "scheduleAdhan" -> {
                    val id = call.argument<Int>("id") ?: return@setMethodCallHandler result.error("ARG", "Missing id", null)
                    val timeMillis = call.argument<Long>("timeMillis") ?: return@setMethodCallHandler result.error("ARG", "Missing timeMillis", null)
                    val soundName = call.argument<String>("soundName") ?: return@setMethodCallHandler result.error("ARG", "Missing soundName", null)
                    val title = call.argument<String>("title") ?: "حان وقت الصلاة"
                    val body = call.argument<String>("body") ?: "حيّ على الصلاة، حيّ على الفلاح."
                    val notificationId = call.argument<Int>("notificationId") ?: (10000 + id)
                    scheduleAdhanAlarm(id, timeMillis, soundName, title, body, notificationId)
                    AdhanAlarmScheduler.persist(this, id, timeMillis, soundName, title, body, notificationId)
                    result.success(true)
                }
                "cancel" -> {
                    val id = call.argument<Int>("id") ?: return@setMethodCallHandler result.error("ARG", "Missing id", null)
                    cancelPrePrayerAlarm(id)
                    cancelAdhanAlarm(id)
                    AdhanAlarmScheduler.remove(this, id)
                    result.success(true)
                }
                "cancelAdhan" -> {
                    val id = call.argument<Int>("id") ?: return@setMethodCallHandler result.error("ARG", "Missing id", null)
                    cancelAdhanAlarm(id)
                    AdhanAlarmScheduler.remove(this, id)
                    result.success(true)
                }
                "cancelAllAdhanAlarms" -> {
                    cancelAllAdhanAlarms()
                    AdhanAlarmScheduler.clearAll(this)
                    result.success(true)
                }
                "stopAdhanPlayback" -> {
                    stopService(Intent(this, AdhanAlarmService::class.java))
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun schedulePrePrayerAlarm(
        id: Int,
        timeMillis: Long,
        soundName: String,
        title: String,
        body: String
    ) {
        PrePrayerAlarmScheduler.schedule(this, id, timeMillis, soundName, title, body)
    }

    private fun scheduleAdhanAlarm(id: Int, timeMillis: Long, soundName: String, title: String, body: String, notificationId: Int) {
        val alarmManager = getSystemService(ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, AdhanAlarmReceiver::class.java).apply {
            putExtra(AdhanAlarmReceiver.EXTRA_SOUND, soundName.trim())
            putExtra(AdhanAlarmReceiver.EXTRA_TITLE, title)
            putExtra(AdhanAlarmReceiver.EXTRA_BODY, body)
            putExtra(AdhanAlarmReceiver.EXTRA_NOTIFICATION_ID, notificationId)
        }
        val pendingIntent = PendingIntent.getBroadcast(this, id, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()) {
                val alarmClock = AlarmManager.AlarmClockInfo(timeMillis, pendingIntent)
                alarmManager.setAlarmClock(alarmClock, pendingIntent)
            } else {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, timeMillis, pendingIntent)
            }
        } else alarmManager.set(AlarmManager.RTC_WAKEUP, timeMillis, pendingIntent)
    }

    private fun cancelPrePrayerAlarm(id: Int) {
        PrePrayerAlarmScheduler.cancel(this, id)
    }

    private fun cancelAdhanAlarm(id: Int) {
        val am = getSystemService(ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(this, id, Intent(this, AdhanAlarmReceiver::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        am.cancel(pi)
        pi.cancel()
    }

    private fun cancelAllAdhanAlarms() {
        for (prayerIndex in 0..4) cancelAdhanAlarm(prayerIndex * 10 + 2)
        // Also silence an Adhan that is already playing when the user disables it.
        stopService(Intent(this, AdhanAlarmService::class.java))
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(POWER_SERVICE) as? PowerManager ?: return false
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestIgnoreBatteryOptimizations() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || isIgnoringBatteryOptimizations()) return
        try {
            startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply { data = Uri.parse("package:$packageName") })
        } catch (_: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            } catch (_: Exception) {
                startActivity(Intent(Settings.ACTION_SETTINGS))
            }
        }
    }
}