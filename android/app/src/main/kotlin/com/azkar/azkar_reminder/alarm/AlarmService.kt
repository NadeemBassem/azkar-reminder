package com.azkar.azkar_reminder.alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import com.azkar.azkar_reminder.R

/**
 * Rings like an alarm clock: plays the adhan on the ALARM audio stream (so the
 * ringer being on silent does not matter), keeps the phone awake, vibrates, and
 * posts a full-screen-intent notification so the alarm screen takes over the
 * lock screen. It stops when the user presses إيقاف or after ten minutes.
 */
class AlarmService : Service() {
    companion object {
        const val ACTION_START = "com.azkar.azkar_reminder.START_ALARM"
        const val ACTION_STOP = "com.azkar.azkar_reminder.STOP_ALARM"
        const val ACTION_SNOOZE = "com.azkar.azkar_reminder.SNOOZE_ALARM"
        const val ACTION_STOPPED = "com.azkar.azkar_reminder.ALARM_STOPPED"
        const val EXTRA_ID = "id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_SOUND = "sound"
        const val EXTRA_KIND = "kind"
        const val EXTRA_SNOOZE_MIN = "snooze_min"
        const val CHANNEL_ID = "alarm_ringing_v1"
        const val NOTIF_ID = 4242
        const val SNOOZE_ID = 900001
        private const val AUTO_STOP_MS = 10 * 60 * 1000L

        @Volatile
        var ringing = false

        fun ringNow(
            ctx: Context,
            title: String,
            body: String,
            sound: String = AlarmScheduler.SOUND_ADHAN,
            kind: String = AlarmScheduler.KIND_PRAYER
        ) {
            val i = Intent(ctx, AlarmService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_ID, -1)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
                putExtra(EXTRA_SOUND, sound)
                putExtra(EXTRA_KIND, kind)
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    ctx.startForegroundService(i)
                } else {
                    ctx.startService(i)
                }
            } catch (ignored: Exception) {
            }
        }

        fun stopRinging(ctx: Context) {
            try {
                ctx.stopService(Intent(ctx, AlarmService::class.java))
            } catch (ignored: Exception) {
            }
            try {
                val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(NOTIF_ID)
            } catch (ignored: Exception) {
            }
            try {
                ctx.sendBroadcast(Intent(ACTION_STOPPED).setPackage(ctx.packageName))
            } catch (ignored: Exception) {
            }
            ringing = false
        }
    }

    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: Any? = null
    private val handler = Handler(Looper.getMainLooper())
    private var title = "حان الآن موعد الصلاة"
    private var body = ""
    private var alarmId = 0
    private var sound = AlarmScheduler.SOUND_ADHAN
    private var kind = AlarmScheduler.KIND_PRAYER

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_SNOOZE -> {
                val mins = intent.getIntExtra(EXTRA_SNOOZE_MIN, 5)
                AlarmScheduler.schedule(
                    this,
                    SNOOZE_ID,
                    System.currentTimeMillis() + mins * 60_000L,
                    intent.getStringExtra(EXTRA_TITLE) ?: title,
                    intent.getStringExtra(EXTRA_BODY) ?: body,
                    intent.getStringExtra(EXTRA_SOUND) ?: sound,
                    intent.getStringExtra(EXTRA_KIND) ?: kind
                )
                stopSelf()
                return START_NOT_STICKY
            }
        }

        if (intent != null) {
            alarmId = intent.getIntExtra(EXTRA_ID, 0)
            intent.getStringExtra(EXTRA_TITLE)?.let { if (it.isNotEmpty()) title = it }
            intent.getStringExtra(EXTRA_BODY)?.let { body = it }
            intent.getStringExtra(EXTRA_SOUND)?.let { if (it.isNotEmpty()) sound = it }
            intent.getStringExtra(EXTRA_KIND)?.let { if (it.isNotEmpty()) kind = it }
        }

        ringing = true
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIF_ID, notification)
        }
        startPlayback()
        startVibration()
        acquireWakeLock()
        handler.removeCallbacksAndMessages(null)
        handler.postDelayed({ stopSelf() }, AUTO_STOP_MS)
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        try {
            player?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        } catch (ignored: Exception) {
        }
        player = null
        try {
            vibrator?.cancel()
        } catch (ignored: Exception) {
        }
        vibrator = null
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (ignored: Exception) {
        }
        wakeLock = null
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                (focusRequest as? AudioFocusRequest)?.let { am.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                am.abandonAudioFocus(null)
            }
        } catch (ignored: Exception) {
        }
        focusRequest = null
        ringing = false
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIF_ID)
        } catch (ignored: Exception) {
        }
        try {
            sendBroadcast(Intent(ACTION_STOPPED).setPackage(packageName))
        } catch (ignored: Exception) {
        }
        super.onDestroy()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        val ch = NotificationChannel(CHANNEL_ID, "رنين المنبه", NotificationManager.IMPORTANCE_HIGH)
        ch.description = "شاشة المنبه وصوت الأذان"
        ch.setSound(null, null)
        ch.enableVibration(false)
        ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        ch.setShowBadge(false)
        nm.createNotificationChannel(ch)
    }

    private fun piFlags(): Int = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    private fun alarmScreenIntent(): Intent = Intent(this, AlarmActivity::class.java).apply {
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        putExtra(EXTRA_ID, alarmId)
        putExtra(EXTRA_TITLE, title)
        putExtra(EXTRA_BODY, body)
        putExtra(EXTRA_SOUND, sound)
        putExtra(EXTRA_KIND, kind)
    }

    private fun buildNotification(): Notification {
        ensureChannel()
        val openPi = PendingIntent.getActivity(this, 2000 + alarmId, alarmScreenIntent(), piFlags())
        val fullScreenPi = PendingIntent.getActivity(this, 3000 + alarmId, alarmScreenIntent(), piFlags())
        val stopPi = PendingIntent.getService(
            this, 4001,
            Intent(this, AlarmService::class.java).apply { action = ACTION_STOP },
            piFlags()
        )
        val snoozePi = PendingIntent.getService(
            this, 4002,
            Intent(this, AlarmService::class.java).apply {
                action = ACTION_SNOOZE
                putExtra(EXTRA_ID, alarmId)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
                putExtra(EXTRA_SOUND, sound)
                putExtra(EXTRA_KIND, kind)
                putExtra(EXTRA_SNOOZE_MIN, 5)
            },
            piFlags()
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setContentIntent(openPi)
            .setFullScreenIntent(fullScreenPi, true)
            .addAction(
                Notification.Action.Builder(
                    android.R.drawable.ic_menu_close_clear_cancel, "إيقاف", stopPi
                ).build()
            )
            .addAction(
                Notification.Action.Builder(
                    android.R.drawable.ic_popup_reminder, "ذكرني مرة أخرى بعد ٥ دقايق", snoozePi
                ).build()
            )
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            builder.setPriority(Notification.PRIORITY_MAX)
        }
        return builder.build()
    }

    private fun startPlayback() {
        // A second alarm while one is ringing replaces the sound, not doubles it.
        try {
            player?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        } catch (ignored: Exception) {
        }
        player = null
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            // A real alarm is heard: if the alarm volume was left low, lift it.
            val max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            if (am.getStreamVolume(AudioManager.STREAM_ALARM) < max) {
                am.setStreamVolume(AudioManager.STREAM_ALARM, max, 0)
            }
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(attrs)
                    .setWillPauseWhenDucked(false)
                    .build()
                am.requestAudioFocus(req)
                focusRequest = req
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            }

            val mp = MediaPlayer()
            mp.setAudioAttributes(attrs)
            // The user may have picked their own sound for this kind of alert.
            val custom = ToneStore.fileFor(this, sound)
            var usedCustom = false
            if (custom != null) {
                try {
                    mp.setDataSource(custom.absolutePath)
                    usedCustom = true
                } catch (e: Exception) {
                    mp.reset()
                    mp.setAudioAttributes(attrs)
                }
            }
            if (!usedCustom) {
                val isPrayer = sound == AlarmScheduler.SOUND_ADHAN || sound in ToneStore.PRAYER_SLOTS
                val rawId = if (isPrayer) R.raw.adhan else R.raw.chime
                val afd = resources.openRawResourceFd(rawId)
                try {
                    mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                } finally {
                    afd.close()
                }
            }
            mp.isLooping = true
            mp.setOnErrorListener { _, _, _ -> true }
            mp.prepare()
            mp.start()
            player = mp
        } catch (e: Exception) {
            // Never leave the alarm silent: fall back to the system alarm sound.
            try {
                val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                val mp = MediaPlayer()
                mp.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                mp.setDataSource(this, uri)
                mp.isLooping = true
                mp.prepare()
                mp.start()
                player = mp
            } catch (ignored: Exception) {
            }
        }
    }

    private fun startVibration() {
        try {
            val v: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            if (v == null || !v.hasVibrator()) return
            vibrator = v
            val pattern = longArrayOf(0, 900, 800)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                v.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                v.vibrate(pattern, 0)
            }
        } catch (ignored: Exception) {
        }
    }

    private fun acquireWakeLock() {
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (wakeLock?.isHeld == true) return
            val wl = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "halty:alarm")
            wl.setReferenceCounted(false)
            wl.acquire(15 * 60 * 1000L)
            wakeLock = wl
        } catch (ignored: Exception) {
        }
    }
}
