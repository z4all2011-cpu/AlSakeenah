package com.alsakeenah.al_sakeenah.reminders

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val id = intent?.getStringExtra(ReminderConstants.EXTRA_REMINDER_ID) ?: return
        val prefs = context.getSharedPreferences(ReminderConstants.PREFS_NAME, Context.MODE_PRIVATE)
        val enabled = prefs.getBoolean(ReminderConstants.enabledKey(id), false)
        if (!enabled) return

        ReminderScheduler.showReminderNotification(context, id, isTest = false)

        // Reschedule the next daily or weekly Friday occurrence immediately
        val spec = ReminderConstants.specs[id] ?: return
        val hour = prefs.getInt(ReminderConstants.hourKey(id), spec.defaultHour)
        val minute = prefs.getInt(ReminderConstants.minuteKey(id), spec.defaultMinute)
        ReminderScheduler.saveAndApplyReminder(context, id, true, hour, minute)
    }
}
