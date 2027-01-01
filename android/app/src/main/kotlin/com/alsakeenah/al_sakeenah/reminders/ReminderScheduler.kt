package com.alsakeenah.al_sakeenah.reminders

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.alsakeenah.al_sakeenah.MainActivity
import com.alsakeenah.al_sakeenah.R
import java.util.Calendar

object ReminderScheduler {

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val audioAttrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val soundChannel = NotificationChannel(
            ReminderConstants.CHANNEL_SOUND_ID,
            ReminderConstants.CHANNEL_SOUND_NAME,
            NotificationManager.IMPORTANCE_DEFAULT
        ).apply {
            description = ReminderConstants.CHANNEL_SOUND_DESC
            setSound(soundUri, audioAttrs)
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 180)
            lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
        }

        val silentChannel = NotificationChannel(
            ReminderConstants.CHANNEL_SILENT_ID,
            ReminderConstants.CHANNEL_SILENT_NAME,
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = ReminderConstants.CHANNEL_SILENT_DESC
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
            lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
        }

        manager.createNotificationChannel(soundChannel)
        manager.createNotificationChannel(silentChannel)
    }

    fun setUseSound(context: Context, useSound: Boolean) {
        val prefs = context.getSharedPreferences(ReminderConstants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean(ReminderConstants.KEY_USE_SOUND, useSound).apply()
        ensureChannels(context)
    }

    fun isUseSound(context: Context): Boolean {
        val prefs = context.getSharedPreferences(ReminderConstants.PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getBoolean(ReminderConstants.KEY_USE_SOUND, true)
    }

    fun setPrayerUseSound(context: Context, useSound: Boolean) {
        val prefs = context.getSharedPreferences(ReminderConstants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean(ReminderConstants.KEY_PRAYER_USE_SOUND, useSound).apply()
        ensureChannels(context)
    }

    fun isPrayerUseSound(context: Context): Boolean {
        val prefs = context.getSharedPreferences(ReminderConstants.PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getBoolean(ReminderConstants.KEY_PRAYER_USE_SOUND, true)
    }

    fun saveAndApplyReminder(
        context: Context,
        id: String,
        enabled: Boolean,
        hour: Int,
        minute: Int
    ) {
        val spec = ReminderConstants.specs[id] ?: return
        val safeHour = hour.coerceIn(0, 23)
        val safeMinute = minute.coerceIn(0, 59)

        val prefs = context.getSharedPreferences(ReminderConstants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean(ReminderConstants.enabledKey(id), enabled)
            .putInt(ReminderConstants.hourKey(id), safeHour)
            .putInt(ReminderConstants.minuteKey(id), safeMinute)
            .apply()

        ensureChannels(context)

        if (enabled) {
            scheduleAlarm(context, spec, safeHour, safeMinute)
        } else {
            cancelAlarm(context, spec)
        }
    }

    fun rescheduleAllEnabled(context: Context) {
        ensureChannels(context)
        val prefs = context.getSharedPreferences(ReminderConstants.PREFS_NAME, Context.MODE_PRIVATE)
        for (spec in ReminderConstants.specs.values) {
            val enabled = prefs.getBoolean(ReminderConstants.enabledKey(spec.id), false)
            if (enabled) {
                val hour = prefs.getInt(ReminderConstants.hourKey(spec.id), spec.defaultHour)
                val minute = prefs.getInt(ReminderConstants.minuteKey(spec.id), spec.defaultMinute)
                scheduleAlarm(context, spec, hour, minute)
            } else {
                cancelAlarm(context, spec)
            }
        }
    }

    fun computeNextTriggerMillis(
        spec: ReminderConstants.ReminderSpec,
        hour: Int,
        minute: Int,
        nowMillis: Long = System.currentTimeMillis()
    ): Long {
        val cal = Calendar.getInstance().apply {
            timeInMillis = nowMillis
            set(Calendar.HOUR_OF_DAY, hour.coerceIn(0, 23))
            set(Calendar.MINUTE, minute.coerceIn(0, 59))
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }

        if (spec.isFridayOnly) {
            val currentDow = cal.get(Calendar.DAY_OF_WEEK)
            var daysUntilFriday = (Calendar.FRIDAY - currentDow + 7) % 7
            if (daysUntilFriday == 0 && cal.timeInMillis <= nowMillis + 15_000L) {
                daysUntilFriday = 7
            }
            cal.add(Calendar.DAY_OF_YEAR, daysUntilFriday)
        } else {
            if (cal.timeInMillis <= nowMillis + 15_000L) {
                cal.add(Calendar.DAY_OF_YEAR, 1)
            }
        }
        return cal.timeInMillis
    }

    private fun buildAlarmPendingIntent(
        context: Context,
        spec: ReminderConstants.ReminderSpec
    ): PendingIntent {
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            action = ReminderConstants.ACTION_FIRE_REMINDER
            putExtra(ReminderConstants.EXTRA_REMINDER_ID, spec.id)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, spec.notificationId, intent, flags)
    }

    private fun scheduleAlarm(
        context: Context,
        spec: ReminderConstants.ReminderSpec,
        hour: Int,
        minute: Int
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val triggerAt = computeNextTriggerMillis(spec, hour, minute)
        val pendingIntent = buildAlarmPendingIntent(context, spec)

        try {
            val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                alarmManager.canScheduleExactAlarms()

            if (canExact) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pendingIntent
                )
            } else {
                // Safe non-crashing fallback on Android 12+ when SCHEDULE_EXACT_ALARM is not granted
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pendingIntent
                )
            }
        } catch (_: SecurityException) {
            try {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pendingIntent
                )
            } catch (_: Exception) {
                alarmManager.setWindow(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    10 * 60 * 1000L,
                    pendingIntent
                )
            }
        }
    }

    private fun cancelAlarm(
        context: Context,
        spec: ReminderConstants.ReminderSpec
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = buildAlarmPendingIntent(context, spec)
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    fun showReminderNotification(
        context: Context,
        id: String,
        isTest: Boolean = false
    ) {
        ensureChannels(context)
        val spec = ReminderConstants.specs[id] ?: ReminderConstants.specs[ReminderConstants.ID_MORNING_ADHKAR]!!
        val useSound = if (!isTest && id.startsWith("prayer_")) {
            isPrayerUseSound(context)
        } else {
            isUseSound(context)
        }
        val channelId = if (useSound) {
            ReminderConstants.CHANNEL_SOUND_ID
        } else {
            ReminderConstants.CHANNEL_SILENT_ID
        }

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(ReminderConstants.EXTRA_REMINDER_TARGET, spec.target)
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val contentIntent = PendingIntent.getActivity(
            context,
            spec.notificationId + 100,
            launchIntent,
            piFlags
        )

        val title = if (isTest) "معاينة إشعار السكينة" else spec.title
        val body = if (isTest) {
            if (useSound) {
                "هذا مثال لإشعار التذكير بصوت هادئ. بارك الله في وقتك وذكرك."
            } else {
                "هذا مثال لإشعار التذكير الصامت بدون صوت أو اهتزاز."
            }
        } else {
            spec.body
        }

        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.drawable.ic_stat_alsakeenah)
            .setColor(0xFF0F5132.toInt())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .setPriority(
                if (useSound) NotificationCompat.PRIORITY_DEFAULT
                else NotificationCompat.PRIORITY_LOW
            )

        if (!useSound) {
            builder.setSilent(true)
        } else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            builder.setVibrate(longArrayOf(0, 180))
        }

        try {
            NotificationManagerCompat.from(context).notify(
                if (isTest) 5199 else spec.notificationId,
                builder.build()
            )
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS denied by user
        }
    }
}
