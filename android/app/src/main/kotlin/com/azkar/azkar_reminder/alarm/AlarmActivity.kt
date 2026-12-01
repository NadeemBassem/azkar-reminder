package com.azkar.azkar_reminder.alarm

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import android.widget.TextView
import com.azkar.azkar_reminder.R
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The alarm screen. It comes up over the lock screen, keeps the screen on, and
 * offers one big إيقاف button (plus ذكرني مرة أخرى). It cannot be dismissed with back.
 */
class AlarmActivity : Activity() {
    private val stoppedReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            finish()
        }
    }

    private var registered = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        try {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                km.requestDismissKeyguard(this, null)
            }
        } catch (ignored: Exception) {
        }

        setContentView(R.layout.activity_alarm)

        val title = intent.getStringExtra(AlarmService.EXTRA_TITLE) ?: "حان الآن موعد الصلاة"
        val body = intent.getStringExtra(AlarmService.EXTRA_BODY) ?: ""
        val time = try {
            SimpleDateFormat("h:mm", Locale("ar", "EG")).format(Date())
        } catch (e: Exception) {
            ""
        }

        val kind = intent.getStringExtra(AlarmService.EXTRA_KIND) ?: AlarmScheduler.KIND_PRAYER
        val sound = intent.getStringExtra(AlarmService.EXTRA_SOUND)
            ?: (if (kind == AlarmScheduler.KIND_PRAYER) AlarmScheduler.SOUND_ADHAN else AlarmScheduler.SOUND_CHIME)
        val isPrayer = kind == AlarmScheduler.KIND_PRAYER
        findViewById<TextView>(R.id.alarm_title).text = title
        findViewById<TextView>(R.id.alarm_body).text = body
        findViewById<TextView>(R.id.alarm_time).text = time
        findViewById<TextView>(R.id.alarm_kind).text =
            if (isPrayer) "مواقيت الصلاة" else "تذكير"
        findViewById<TextView>(R.id.alarm_hint).text =
            if (isPrayer) "الأذان شغال. دوس إيقاف عشان توقفه."
            else "المنبه شغال. دوس إيقاف عشان توقفه."

        findViewById<TextView>(R.id.alarm_stop).setOnClickListener {
            AlarmService.stopRinging(this)
            finish()
        }
        findViewById<TextView>(R.id.alarm_snooze).setOnClickListener {
            AlarmScheduler.schedule(
                this,
                AlarmService.SNOOZE_ID,
                System.currentTimeMillis() + 5 * 60_000L,
                title,
                body,
                sound,
                kind
            )
            AlarmService.stopRinging(this)
            finish()
        }
    }

    override fun onStart() {
        super.onStart()
        if (!registered) {
            try {
                val filter = IntentFilter(AlarmService.ACTION_STOPPED)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    registerReceiver(stoppedReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
                } else {
                    @Suppress("UnspecifiedRegisterReceiverFlag")
                    registerReceiver(stoppedReceiver, filter)
                }
                registered = true
            } catch (ignored: Exception) {
            }
        }
    }

    override fun onStop() {
        if (registered) {
            try {
                unregisterReceiver(stoppedReceiver)
            } catch (ignored: Exception) {
            }
            registered = false
        }
        super.onStop()
    }

    @Deprecated("The alarm screen is dismissed with إيقاف only")
    override fun onBackPressed() {
        // Deliberately do nothing.
    }
}
