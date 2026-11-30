package com.azkar.azkar_reminder.alarm

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Dart side of the alarm: schedule, cancel, ring now, and the permissions. */
class AlarmPlugin(private val ctx: Context) : MethodChannel.MethodCallHandler {

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "schedule" -> {
                val id = (call.argument<Number>("id") ?: 0).toInt()
                val at = (call.argument<Number>("at") ?: 0L).toLong()
                val title = call.argument<String>("title") ?: ""
                val body = call.argument<String>("body") ?: ""
                val sound = call.argument<String>("sound") ?: AlarmScheduler.SOUND_ADHAN
                val kind = call.argument<String>("kind") ?: AlarmScheduler.KIND_PRAYER
                val repeat = call.argument<String>("repeat") ?: AlarmScheduler.REPEAT_NONE
                AlarmScheduler.schedule(ctx, id, at, title, body, sound, kind, repeat)
                result.success(true)
            }
            "cancel" -> {
                AlarmScheduler.cancel(ctx, (call.argument<Number>("id") ?: 0).toInt())
                result.success(true)
            }
            "cancelAll" -> {
                AlarmScheduler.cancelAll(ctx)
                result.success(true)
            }
            "pendingCount" -> result.success(AlarmScheduler.count(ctx))
            "ringNow" -> {
                AlarmService.ringNow(
                    ctx,
                    call.argument<String>("title") ?: "حان الآن موعد الصلاة",
                    call.argument<String>("body") ?: "دي تجربة صوت الأذان",
                    call.argument<String>("sound") ?: AlarmScheduler.SOUND_ADHAN,
                    call.argument<String>("kind") ?: AlarmScheduler.KIND_PRAYER
                )
                result.success(true)
            }
            "stop" -> {
                AlarmService.stopRinging(ctx)
                result.success(true)
            }
            "isRinging" -> result.success(AlarmService.ringing)
            "canUseFullScreenIntent" -> result.success(canUseFullScreenIntent())
            "openFullScreenIntentSettings" -> {
                openFullScreenIntentSettings()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun canUseFullScreenIntent(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return true
        return try {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.canUseFullScreenIntent()
        } catch (e: Exception) {
            false
        }
    }

    private fun openFullScreenIntentSettings() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val i = Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
                i.data = Uri.parse("package:${ctx.packageName}")
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                ctx.startActivity(i)
                return
            }
        } catch (ignored: Exception) {
        }
        try {
            val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            i.data = Uri.parse("package:${ctx.packageName}")
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            ctx.startActivity(i)
        } catch (ignored: Exception) {
        }
    }

    companion object {
        const val CHANNEL = "halty/alarm"
    }
}
