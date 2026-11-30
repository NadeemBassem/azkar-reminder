package com.azkar.azkar_reminder.alarm

import android.content.Context
import java.io.File

/**
 * The sound the user picked for each kind of alert, copied into the app's own
 * storage so it keeps working after a reboot, and even if the original file is
 * moved or deleted. Looked up when the alarm rings, so a new pick applies to
 * alarms that are already scheduled.
 */
object ToneStore {
    private const val PREFS = "halty_tones"
    val PRAYER_SLOTS = setOf("fajr", "dhuhr", "asr", "maghrib", "isha")

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun dir(ctx: Context): File = File(ctx.filesDir, "tones").apply { mkdirs() }

    /** The picked file for this slot, or null when none is set or it vanished. */
    fun fileFor(ctx: Context, slot: String): File? {
        val p = prefs(ctx).getString("path_$slot", null) ?: return null
        val f = File(p)
        return if (f.exists() && f.length() > 0) f else null
    }

    fun nameFor(ctx: Context, slot: String): String? {
        if (fileFor(ctx, slot) == null) return null
        return prefs(ctx).getString("name_$slot", null)
    }

    fun allNames(ctx: Context): Map<String, String> {
        val out = HashMap<String, String>()
        for (k in prefs(ctx).all.keys) {
            if (!k.startsWith("name_")) continue
            val slot = k.removePrefix("name_")
            nameFor(ctx, slot)?.let { out[slot] = it }
        }
        return out
    }

    fun newTarget(ctx: Context, slot: String): File =
        File(dir(ctx), slot + "_" + System.currentTimeMillis() + ".snd")

    fun set(ctx: Context, slot: String, file: File, name: String) {
        val old = prefs(ctx).getString("path_$slot", null)
        prefs(ctx).edit().putString("path_$slot", file.absolutePath)
            .putString("name_$slot", name).apply()
        if (old != null && old != file.absolutePath) File(old).delete()
    }

    fun clear(ctx: Context, slot: String) {
        val old = prefs(ctx).getString("path_$slot", null)
        prefs(ctx).edit().remove("path_$slot").remove("name_$slot").apply()
        if (old != null) File(old).delete()
    }
}
