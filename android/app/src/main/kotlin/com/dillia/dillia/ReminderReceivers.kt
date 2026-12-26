package com.dillia.dillia

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.Manifest
import android.os.Build
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import java.util.Calendar

object DailyReminderScheduler {
    private const val PREFS_NAME = "dillia_daily_reminder"
    private const val KEY_ENABLED = "enabled"
    private const val KEY_HOUR = "hour"
    private const val KEY_MINUTE = "minute"
    private const val KEY_TITLE = "title"
    private const val KEY_BODY = "body"

    // Yeni kanal kimliği: yüksek öncelikli (baş üstü / sesli) bildirim garantisi
    const val CHANNEL_ID = "dillia_daily_reminder_v2"
    private const val ALARM_REQUEST_CODE = 4107
    const val NOTIFICATION_ID = 4108
    private const val TEST_NOTIFICATION_ID = 4110

    fun areNotificationsEnabled(context: Context): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            return false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            return ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Günlük Hatırlatma",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Dillia günlük kelime ve tekrar hatırlatmaları"
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }
    }

    fun saveAndSchedule(
        context: Context,
        hour: Int,
        minute: Int,
        title: String,
        body: String,
    ): Boolean {
        if (!areNotificationsEnabled(context)) {
            return false
        }
        val safeHour = hour.coerceIn(0, 23)
        val safeMinute = minute.coerceIn(0, 59)
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_ENABLED, true)
            .putInt(KEY_HOUR, safeHour)
            .putInt(KEY_MINUTE, safeMinute)
            .putString(KEY_TITLE, title)
            .putString(KEY_BODY, body)
            .apply()

        scheduleNextAlarm(context, safeHour, safeMinute)
        return true
    }

    fun cancel(context: Context) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_ENABLED, false)
            .apply()

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.cancel(buildPendingIntent(context))
    }

    fun rescheduleIfEnabled(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return
        val hour = prefs.getInt(KEY_HOUR, 20)
        val minute = prefs.getInt(KEY_MINUTE, 0)
        scheduleNextAlarm(context, hour, minute)
    }

    fun readMessage(context: Context): Pair<String, String> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val title = prefs.getString(KEY_TITLE, "Dillia") ?: "Dillia"
        val body =
            prefs.getString(KEY_BODY, "Bugünkü kelimelerin ve tekrarların seni bekliyor.")
                ?: "Bugünkü kelimelerin ve tekrarların seni bekliyor."
        return title to body
    }

    fun postNotificationNow(
        context: Context,
        title: String,
        body: String,
        notificationId: Int = NOTIFICATION_ID,
    ): Boolean {
        if (!areNotificationsEnabled(context)) return false
        ensureChannel(context)

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        // ÖNEMLİ: AdaptiveIconDrawable (ic_launcher) yerine monokrom vektör ikon
        // kullanılır; aksi halde Android 8+ bildirimi düşürür.
        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_dillia)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .build()

        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return try {
            manager.notify(notificationId, notification)
            true
        } catch (_: SecurityException) {
            false
        }
    }

    fun showTestNotification(context: Context, title: String, body: String): Boolean {
        return postNotificationNow(
            context = context,
            title = title,
            body = body,
            notificationId = TEST_NOTIFICATION_ID,
        )
    }

    private fun scheduleNextAlarm(context: Context, hour: Int, minute: Int) {
        ensureChannel(context)
        val now = Calendar.getInstance()
        val next = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (!after(now)) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }
        val triggerAtMillis = next.timeInMillis
        val pendingIntent = buildPendingIntent(context)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        // Doze modunda 15+ dakika gecikmeyi önlemek için tam zamanlı alarm kullan;
        // Android 12+ cihazda tam saat izni kapalıysa 1 dakikalık pencereye düş.
        val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }

        if (canExact) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent,
                    )
                } else {
                    alarmManager.setExact(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent,
                    )
                }
                return
            } catch (_: SecurityException) {
                // Tam alarm izni sonradan kapatıldıysa pencere moduna düş.
            }
        }

        alarmManager.setWindow(
            AlarmManager.RTC_WAKEUP,
            triggerAtMillis,
            60_000L,
            pendingIntent,
        )
    }

    private fun buildPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, ReminderAlarmReceiver::class.java)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, ALARM_REQUEST_CODE, intent, flags)
    }
}

class ReminderAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val (title, body) = DailyReminderScheduler.readMessage(context)
        DailyReminderScheduler.postNotificationNow(context, title, body)
        // Ertesi gün aynı saat için alarmı yeniden kur.
        DailyReminderScheduler.rescheduleIfEnabled(context)
    }
}

class ReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        DailyReminderScheduler.rescheduleIfEnabled(context)
    }
}
