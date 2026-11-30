package com.azkar.azkar_reminder.alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import org.json.JSONArray
import org.json.JSONObject

/**
 * Schedules real alarm-clock alarms with [AlarmManager.setAlarmClock]: they are
 * exact, they wake the phone out of doze, they show the system alarm icon, and
 * they do not need the SCHEDULE_EXACT_ALARM grant.
 *
 * Every alarm is mirrored into SharedPreferences so a reboot (or an app update)
 * can put them back without the user opening the app.
 */
object AlarmScheduler {
    private const val PREFS = "halty_alarms"
    private const val KEY = "alarms"

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun piFlags(): Int =
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    private fun fireIntent(ctx: Context, id: Int, title: String, body: String): Intent =
        Intent(ctx, AlarmReceiver::class.java).apply {
            action = AlarmReceiver.ACTION_ALARM
            putExtra(AlarmReceiver.EXTRA_ID, id)
            putExtra(AlarmReceiver.EXTRA_TITLE, title)
            putExtra(AlarmReceiver.EXTRA_BODY, body)
        }

    fun schedule(ctx: Context, id: Int, at: Long, title: String, body: String) {
        val now = System.currentTimeMillis()
        // A time that just passed still rings right away; anything older than a
        // few minutes is stale and gets dropped.
        if (at < now - 5 * 60_000L) return
        val trigger = if (at < now) now + 1000L else at
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(ctx, id, fireIntent(ctx, id, title, body), piFlags())
        val show = PendingIntent.getActivity(
            ctx, id, Intent(ctx, AlarmActivity::class.java), piFlags()
        )
        try {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(trigger, show), pi)
        } catch (e: Exception) {
            try {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pi)
            } catch (ignored: Exception) {
            }
        }
        save(ctx, id, trigger, title, body)
    }

    fun cancel(ctx: Context, id: Int) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            ctx, id, fireIntent(ctx, id, "", ""), PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pi != null) {
            am.cancel(pi)
            pi.cancel()
        }
        val list = load(ctx)
        val out = JSONArray()
        for (i in 0 until list.length()) {
            val o = list.optJSONObject(i) ?: continue
            if (o.optInt("id", -1) != id) out.put(o)
        }
        prefs(ctx).edit().putString(KEY, out.toString()).apply()
    }

    fun cancelAll(ctx: Context) {
        val list = load(ctx)
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until list.length()) {
            val o = list.optJSONObject(i) ?: continue
            val id = o.optInt("id", -1)
            if (id < 0) continue
            val pi = PendingIntent.getBroadcast(
                ctx, id, fireIntent(ctx, id, "", ""), PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pi != null) {
                am.cancel(pi)
                pi.cancel()
            }
        }
        prefs(ctx).edit().putString(KEY, "[]").apply()
    }

    /** Drops one alarm from the store after it fired (or was cancelled). */
    fun remove(ctx: Context, id: Int) {
        val list = load(ctx)
        val out = JSONArray()
        for (i in 0 until list.length()) {
            val o = list.optJSONObject(i) ?: continue
            if (o.optInt("id", -1) != id) out.put(o)
        }
        prefs(ctx).edit().putString(KEY, out.toString()).apply()
    }

    fun count(ctx: Context): Int {
        val list = load(ctx)
        val now = System.currentTimeMillis()
        var n = 0
        for (i in 0 until list.length()) {
            val o = list.optJSONObject(i) ?: continue
            if (o.optLong("at", 0L) > now) n++
        }
        return n
    }

    /** Re-arms everything still in the future, after a reboot or an update. */
    fun restore(ctx: Context) {
        val list = load(ctx)
        val items = ArrayList<JSONObject>()
        for (i in 0 until list.length()) {
            val o = list.optJSONObject(i) ?: continue
            items.add(o)
        }
        prefs(ctx).edit().putString(KEY, "[]").apply()
        val now = System.currentTimeMillis()
        for (o in items) {
            val at = o.optLong("at", 0L)
            if (at <= now) continue
            schedule(
                ctx,
                o.optInt("id", 0),
                at,
                o.optString("title", ""),
                o.optString("body", "")
            )
        }
    }

    private fun load(ctx: Context): JSONArray {
        val raw = prefs(ctx).getString(KEY, "[]") ?: "[]"
        return try {
            JSONArray(raw)
        } catch (e: Exception) {
            JSONArray()
        }
    }

    private fun save(ctx: Context, id: Int, at: Long, title: String, body: String) {
        val list = load(ctx)
        val out = JSONArray()
        for (i in 0 until list.length()) {
            val o = list.optJSONObject(i) ?: continue
            if (o.optInt("id", -1) != id) out.put(o)
        }
        val o = JSONObject()
        o.put("id", id)
        o.put("at", at)
        o.put("title", title)
        o.put("body", body)
        out.put(o)
        prefs(ctx).edit().putString(KEY, out.toString()).apply()
    }
}
