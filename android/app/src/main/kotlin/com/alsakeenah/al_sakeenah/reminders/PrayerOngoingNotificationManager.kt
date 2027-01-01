package com.alsakeenah.al_sakeenah.reminders

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.alsakeenah.al_sakeenah.MainActivity
import com.alsakeenah.al_sakeenah.R
import java.util.Calendar

/**
 * مدير الإشعار الثابت الاختياري للعدّ التنازلي للصلاة القادمة والتاريخ الهجري:
 * - صامت تماماً (IMPORTANCE_LOW، بدون صوت ولا اهتزاز، VISIBILITY_PUBLIC).
 * - صديق للبطارية بنسبة 100%: لا يشغّل أي خدمة خلفية توقظ المعالج كل ثانية،
 *   بل يعتمد على Chronometer الأصلي في أندرويد مع جدولة منبّه واحد خفيف عند
 *   انتهاء وقت الصلاة القادمة (أو منتصف الليل لتحديث التاريخ الهجري).
 */
object PrayerOngoingNotificationManager {

    private const val KEY_ENABLED = "ongoing_prayer_enabled"
    private const val KEY_CITY_NAME = "ongoing_prayer_city"
    private const val KEY_LAT = "ongoing_prayer_lat"
    private const val KEY_LNG = "ongoing_prayer_lng"
    private const val KEY_UTC_OFFSET = "ongoing_prayer_utc_offset"
    private const val KEY_METHOD = "ongoing_prayer_method"
    private const val KEY_MADHAB = "ongoing_prayer_madhab"
    private const val KEY_HIJRI_OFFSET = "ongoing_prayer_hijri_offset"

    private const val REFRESH_REQUEST_CODE = 5302

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val existing = manager.getNotificationChannel(ReminderConstants.CHANNEL_PRAYER_ONGOING_ID)
        if (existing != null) return

        val channel = NotificationChannel(
            ReminderConstants.CHANNEL_PRAYER_ONGOING_ID,
            ReminderConstants.CHANNEL_PRAYER_ONGOING_NAME,
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = ReminderConstants.CHANNEL_PRAYER_ONGOING_DESC
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
            lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(channel)
    }

    fun saveAndSync(
        context: Context,
        enabled: Boolean,
        cityName: String,
        latitude: Double,
        longitude: Double,
        utcOffsetHours: Double,
        method: String,
        madhab: String,
        hijriDayOffset: Int
    ) {
        val prefs = context.getSharedPreferences(ReminderConstants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean(KEY_ENABLED, enabled)
            .putString(KEY_CITY_NAME, cityName)
            .putString(KEY_LAT, latitude.toString())
            .putString(KEY_LNG, longitude.toString())
            .putString(KEY_UTC_OFFSET, utcOffsetHours.toString())
            .putString(KEY_METHOD, method)
            .putString(KEY_MADHAB, madhab)
            .putInt(KEY_HIJRI_OFFSET, hijriDayOffset.coerceIn(-2, 2))
            .apply()

        if (enabled) {
            refreshIfEnabled(context)
        } else {
            cancel(context)
        }
    }

    fun refreshIfEnabled(context: Context) {
        val prefs = context.getSharedPreferences(ReminderConstants.PREFS_NAME, Context.MODE_PRIVATE)
        val enabled = prefs.getBoolean(KEY_ENABLED, false)
        if (!enabled) {
            cancel(context)
            return
        }

        val config = PrayerTimesCalculator.Config(
            cityName = prefs.getString(KEY_CITY_NAME, "القاهرة") ?: "القاهرة",
            latitude = prefs.getString(KEY_LAT, "30.0444")?.toDoubleOrNull() ?: 30.0444,
            longitude = prefs.getString(KEY_LNG, "31.2357")?.toDoubleOrNull() ?: 31.2357,
            utcOffsetHours = prefs.getString(KEY_UTC_OFFSET, "2.0")?.toDoubleOrNull() ?: 2.0,
            method = prefs.getString(KEY_METHOD, "egyptian") ?: "egyptian",
            madhab = prefs.getString(KEY_MADHAB, "shafii") ?: "shafii",
            hijriDayOffset = prefs.getInt(KEY_HIJRI_OFFSET, 0).coerceIn(-2, 2)
        )

        ensureChannel(context)

        val nowMillis = System.currentTimeMillis()
        val nowCal = Calendar.getInstance().apply { timeInMillis = nowMillis }
        val hijriText = HijriCalendarHelper.fromCalendar(nowCal, config.hijriDayOffset).formattedArabic
        val nextPrayer = PrayerTimesCalculator.resolveNextPrayer(config, nowMillis)

        val remainingMs = (nextPrayer.triggerMillis - nowMillis).coerceAtLeast(1000L)
        val chronometerBase = SystemClock.elapsedRealtime() + remainingMs

        val labelText = "متبقي على ${nextPrayer.prayerFullTitle}"
        val timeCityText = "• ${nextPrayer.formattedTimeArabic} • ${config.cityName}"

        val remoteViews = RemoteViews(context.packageName, R.layout.notification_prayer_ongoing).apply {
            setTextViewText(R.id.notif_prayer_label, labelText)
            setTextViewText(R.id.notif_hijri_date, hijriText)
            setTextViewText(R.id.notif_prayer_time_city, timeCityText)
            setChronometer(R.id.notif_prayer_chronometer, chronometerBase, null, true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                setChronometerCountDown(R.id.notif_prayer_chronometer, true)
            }
        }

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(ReminderConstants.EXTRA_REMINDER_TARGET, "prayer_times")
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            ReminderConstants.NOTIFICATION_ID_PRAYER_ONGOING + 10,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(context, ReminderConstants.CHANNEL_PRAYER_ONGOING_ID)
            .setSmallIcon(R.drawable.ic_stat_alsakeenah)
            .setColor(0xFF0F5132.toInt())
            .setContentTitle("$labelText (${nextPrayer.formattedTimeArabic})")
            .setContentText("$hijriText • ${config.cityName}")
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setWhen(nextPrayer.triggerMillis)
            .setShowWhen(true)
            .setCustomContentView(remoteViews)
            .setCustomBigContentView(remoteViews)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setAutoCancel(false)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(contentIntent)

        try {
            NotificationManagerCompat.from(context).notify(
                ReminderConstants.NOTIFICATION_ID_PRAYER_ONGOING,
                builder.build()
            )
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS denied
        }

        // Schedule a single lightweight refresh at the next prayer transition or midnight (Hijri rollover)
        val nextMidnight = Calendar.getInstance().apply {
            timeInMillis = nowMillis
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 3)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis

        val refreshAt = minOf(nextPrayer.triggerMillis + 1500L, nextMidnight)
        scheduleNextRefresh(context, refreshAt)
    }

    fun cancel(context: Context) {
        NotificationManagerCompat.from(context).cancel(
            ReminderConstants.NOTIFICATION_ID_PRAYER_ONGOING
        )
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = buildRefreshPendingIntent(context)
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    private fun buildRefreshPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, PrayerOngoingRefreshReceiver::class.java).apply {
            action = ReminderConstants.ACTION_REFRESH_PRAYER_ONGOING
        }
        return PendingIntent.getBroadcast(
            context,
            REFRESH_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun scheduleNextRefresh(context: Context, triggerAtMillis: Long) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = buildRefreshPendingIntent(context)
        val safeTrigger = maxOf(triggerAtMillis, System.currentTimeMillis() + 5_000L)

        try {
            val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                alarmManager.canScheduleExactAlarms()
            if (canExact) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC,
                    safeTrigger,
                    pendingIntent
                )
            } else {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC,
                    safeTrigger,
                    pendingIntent
                )
            }
        } catch (_: SecurityException) {
            try {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC,
                    safeTrigger,
                    pendingIntent
                )
            } catch (_: Exception) {
                alarmManager.setWindow(
                    AlarmManager.RTC,
                    safeTrigger,
                    60_000L,
                    pendingIntent
                )
            }
        }
    }
}
