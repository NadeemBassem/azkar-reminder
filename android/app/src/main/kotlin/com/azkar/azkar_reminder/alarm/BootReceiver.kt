package com.azkar.azkar_reminder.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Puts the alarms back after a reboot or after the app is updated. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            AlarmScheduler.restore(context)
        } catch (ignored: Exception) {
        }
    }
}
