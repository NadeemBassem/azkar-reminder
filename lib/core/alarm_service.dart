import 'package:flutter/services.dart';

/// The phone's own alarm clock, used for prayer times and the test buttons.
///
/// A plain notification cannot ring like an alarm: it plays a short sound once,
/// it can be muted by the notification channel, and it never takes over the
/// screen. This talks to the Android side instead, which schedules an
/// AlarmManager alarm-clock alarm, rings the adhan on the alarm audio stream
/// from a foreground service, and shows a full-screen alarm screen with an
/// إيقاف button over the lock screen.
/// Which sound an alarm rings with: the adhan for prayer, a short chime for
/// every other reminder.
const alarmSoundAdhan = 'adhan';
const alarmSoundChime = 'chime';

/// What the alarm screen calls itself.
const alarmKindPrayer = 'prayer';
const alarmKindReminder = 'reminder';

/// How an alarm repeats by itself, without the app running.
const alarmRepeatNone = 'none';
const alarmRepeatDaily = 'daily';
const alarmRepeatWeekly = 'weekly';

class AlarmService {
  static const MethodChannel _ch = MethodChannel('halty/alarm');

  /// Schedules one alarm. Returns false when the phone refused the call, so the
  /// caller can stay honest about it. A time up to a minute in the past still
  /// rings straight away, which covers a reschedule happening exactly at the
  /// prayer minute.
  static Future<bool> schedule({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    String sound = alarmSoundAdhan,
    String kind = alarmKindPrayer,
    String repeat = alarmRepeatNone,
  }) async {
    try {
      final ok = await _ch.invokeMethod<bool>('schedule', {
        'id': id,
        'at': when.millisecondsSinceEpoch,
        'title': title,
        'body': body,
        'sound': sound,
        'kind': kind,
        'repeat': repeat,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancelAll() async {
    try {
      await _ch.invokeMethod('cancelAll');
    } catch (_) {}
  }

  static Future<void> stop() async {
    try {
      await _ch.invokeMethod('stop');
    } catch (_) {}
  }

  /// Rings the adhan right now, exactly like a prayer alarm.
  static Future<void> ringNow({
    String title = 'حان الآن موعد الصلاة',
    String body = 'دي تجربة صوت الأذان',
    String sound = alarmSoundAdhan,
    String kind = alarmKindPrayer,
  }) async {
    try {
      await _ch.invokeMethod('ringNow',
          {'title': title, 'body': body, 'sound': sound, 'kind': kind});
    } catch (_) {}
  }

  static Future<int> pendingCount() async {
    try {
      return await _ch.invokeMethod<int>('pendingCount') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Android 14 and newer only let an app take over the lock screen when the
  /// user allows full-screen notifications. Everything else (the ringing sound,
  /// the notification with إيقاف) works without it.
  static Future<bool> canUseFullScreenIntent() async {
    try {
      return await _ch.invokeMethod<bool>('canUseFullScreenIntent') ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openFullScreenIntentSettings() async {
    try {
      await _ch.invokeMethod('openFullScreenIntentSettings');
    } catch (_) {}
  }
}
