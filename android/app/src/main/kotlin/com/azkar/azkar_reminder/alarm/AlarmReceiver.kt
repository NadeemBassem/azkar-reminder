package com.azkar.azkar_reminder.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/** The alarm itself fired: start the ringing service and try to show the screen. */
class AlarmReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_ALARM = "com.azkar.azkar_reminder.ALARM_FIRED"
        const val EXTRA_ID = "id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ID, 0)
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "حان الآن موعد الصلاة"
        val body = intent.getStringExtra(EXTRA_BODY) ?: ""
        AlarmScheduler.remove(context, id)

        val svc = Intent(context, AlarmService::class.java).apply {
            action = AlarmService.ACTION_START
            putExtra(EXTRA_ID, id)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(svc)
            } else {
                context.startService(svc)
            }
        } catch (ignored: Exception) {
        }

        // The guaranteed way to get the alarm screen is the full-screen intent
        // the service posts. This direct start is a bonus for the cases where
        // Android allows it (older versions, phone already unlocked).
        try {
            val act = Intent(context, AlarmActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                putExtra(EXTRA_ID, id)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
            }
            context.startActivity(act)
        } catch (ignored: Exception) {
        }
    }
}
