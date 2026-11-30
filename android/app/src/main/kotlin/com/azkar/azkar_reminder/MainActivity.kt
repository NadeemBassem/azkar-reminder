package com.azkar.azkar_reminder

import android.app.Activity
import android.content.Intent
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.provider.OpenableColumns
import com.azkar.azkar_reminder.alarm.AlarmPlugin
import com.azkar.azkar_reminder.alarm.ToneStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingSlot: String? = null
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AlarmPlugin(applicationContext).attach(flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "halty/tones")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "names" -> result.success(ToneStore.allNames(applicationContext))
                    "clear" -> {
                        ToneStore.clear(applicationContext, call.argument<String>("slot") ?: "")
                        result.success(true)
                    }
                    "pickFile", "pickRingtone" -> {
                        if (pendingResult != null) {
                            result.success(mapOf("error" to "busy"))
                            return@setMethodCallHandler
                        }
                        val slot = call.argument<String>("slot") ?: ""
                        pendingSlot = slot
                        pendingResult = result
                        try {
                            if (call.method == "pickFile") {
                                val i = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "audio/*"
                                }
                                startActivityForResult(i, REQ_FILE)
                            } else {
                                val i = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                                    putExtra(
                                        RingtoneManager.EXTRA_RINGTONE_TYPE,
                                        RingtoneManager.TYPE_ALARM or RingtoneManager.TYPE_RINGTONE or
                                            RingtoneManager.TYPE_NOTIFICATION
                                    )
                                    putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, false)
                                    putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                                }
                                startActivityForResult(i, REQ_RINGTONE)
                            }
                        } catch (e: Exception) {
                            finishPick(mapOf("error" to "nopicker"))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun finishPick(map: Map<String, String>?) {
        val r = pendingResult
        pendingResult = null
        pendingSlot = null
        r?.success(map)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQ_FILE && requestCode != REQ_RINGTONE) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val slot = pendingSlot
        if (slot == null || pendingResult == null) return
        if (resultCode != Activity.RESULT_OK || data == null) {
            finishPick(null)
            return
        }
        val uri: Uri? = if (requestCode == REQ_RINGTONE) {
            data.getParcelableExtra<Uri>(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        } else data.data
        if (uri == null) {
            finishPick(null)
            return
        }
        Thread {
            val res = copyTone(slot, uri)
            runOnUiThread { finishPick(res) }
        }.start()
    }

    private fun displayName(uri: Uri): String {
        try {
            contentResolver.query(uri, null, null, null, null)?.use { c ->
                val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && c.moveToFirst()) {
                    val n = c.getString(idx)
                    if (!n.isNullOrBlank()) return n
                }
            }
        } catch (ignored: Exception) {
        }
        try {
            val t = RingtoneManager.getRingtone(this, uri)?.getTitle(this)
            if (!t.isNullOrBlank()) return t
        } catch (ignored: Exception) {
        }
        return uri.lastPathSegment ?: "ملف صوتي"
    }

    private fun copyTone(slot: String, uri: Uri): Map<String, String> {
        val target = ToneStore.newTarget(applicationContext, slot)
        try {
            val max = 30L * 1024 * 1024
            var total = 0L
            contentResolver.openInputStream(uri).use { input ->
                if (input == null) return mapOf("error" to "read")
                target.outputStream().use { out ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        total += n
                        if (total > max) {
                            target.delete()
                            return mapOf("error" to "big")
                        }
                        out.write(buf, 0, n)
                    }
                }
            }
            // Make sure it is really a sound the phone can play.
            val mp = MediaPlayer()
            try {
                mp.setDataSource(target.absolutePath)
                mp.prepare()
            } catch (e: Exception) {
                target.delete()
                return mapOf("error" to "format")
            } finally {
                mp.release()
            }
            val name = displayName(uri)
            ToneStore.set(applicationContext, slot, target, name)
            return mapOf("name" to name)
        } catch (e: Exception) {
            target.delete()
            return mapOf("error" to "read")
        }
    }

    companion object {
        const val REQ_FILE = 7101
        const val REQ_RINGTONE = 7102
    }
}
