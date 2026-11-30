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
        const val EXTRA_SOUND = "sound"
        const val EXTRA_KIND = "kind"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ID, 0)
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "حان الآن موعد الصلاة"
        val body = intent.getStringExtra(EXTRA_BODY) ?: ""
        val sound = intent.getStringExtra(EXTRA_SOUND) ?: AlarmScheduler.SOUND_ADHAN
        val kind = intent.getStringExtra(EXTRA_KIND) ?: AlarmScheduler.KIND_PRAYER

        // A daily or weekly reminder arms its next occurrence before ringing, so
        // it keeps coming even if the app is never opened again.
        AlarmScheduler.rearmAfterFire(context, id)

        val svc = Intent(context, AlarmService::class.java).apply {
            action = AlarmService.ACTION_START
            putExtra(EXTRA_ID, id)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_SOUND, sound)
            putExtra(EXTRA_KIND, kind)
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
                putExtra(EXTRA_SOUND, sound)
                putExtra(EXTRA_KIND, kind)
            }
            context.startActivity(act)
        } catch (ignored: Exception) {
        }
    }
}
