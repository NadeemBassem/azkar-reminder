package com.azkar.azkar_reminder

import com.azkar.azkar_reminder.alarm.AlarmPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AlarmPlugin(applicationContext).attach(flutterEngine.dartExecutor.binaryMessenger)
    }
}
