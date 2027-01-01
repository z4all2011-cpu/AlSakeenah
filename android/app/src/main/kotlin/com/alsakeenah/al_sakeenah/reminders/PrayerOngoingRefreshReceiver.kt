package com.alsakeenah.al_sakeenah.reminders

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * يستقبل منبّه الانتقال إلى الصلاة التالية (أو منتصف الليل لتحديث التاريخ الهجري)
 * ويحدّث الإشعار الثابت فوراً بدون تشغيل Flutter.
 */
class PrayerOngoingRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        PrayerOngoingNotificationManager.refreshIfEnabled(context)
    }
}
