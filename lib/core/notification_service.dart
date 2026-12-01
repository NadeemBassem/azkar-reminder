import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'alarm_service.dart';
import 'hijri_service.dart';
import 'prayer_service.dart';
import 'settings.dart';
import 'tone_service.dart';
import 'util.dart';

/// Everything that reminds the user goes through the phone's alarm clock now:
/// a ringing screen with إيقاف and ذكرني مرة أخرى, sound on the alarm stream.
///
/// A prayer rings with the adhan. Everything else (morning and evening azkar,
/// the user's own reminders, Islamic occasions, sunrise) rings with a short
/// chime instead, so the adhan stays for prayer only.

typedef PayloadHandler = void Function(String? payload);

const prayerDaysAhead = 28;

/// What happened when the one-minute test was requested, so the UI can be
/// honest instead of promising a notification that can never appear.
enum TestResult { scheduledExact, scheduledInexact, notificationsBlocked, failed }

class Notifier {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// Ids for the alarm-clock alarms this pass creates. Prayers and the two
  /// azkar alarms use fixed ids; everything else takes the next number.
  static int _nativeId = 500;

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init(PayloadHandler onTap) async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (r) => onTap(r.payload),
    );
    _ready = true;
  }

  static Future<String?> launchPayload() async {
    final d = await _plugin.getNotificationAppLaunchDetails();
    if (d != null && d.didNotificationLaunchApp) return d.notificationResponse?.payload;
    return null;
  }

  // ---- permissions ----
  static Future<bool> notificationsAllowed() async =>
      (await _android?.areNotificationsEnabled()) ?? true;
  static Future<bool> exactAllowed() async =>
      (await _android?.canScheduleExactNotifications()) ?? true;
  static Future<void> requestNotifications() async => _android?.requestNotificationsPermission();
  static Future<void> requestExact() async => _android?.requestExactAlarmsPermission();

  // ---- scheduling ----
  static DateTime _nextAt(int minutes, {DateTime? from}) {
    final now = from ?? DateTime.now();
    var d = DateTime(now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
    if (!d.isAfter(now)) d = DateTime(now.year, now.month, now.day + 1, minutes ~/ 60, minutes % 60);
    return d;
  }

  /// One alarm on the phone's alarm clock. Prayers pass the adhan; everything
  /// else keeps the chime.
  static Future<bool> _alarm(
    int id,
    DateTime when,
    String title,
    String body, {
    String sound = 'reminder',
    String repeat = alarmRepeatNone,
  }) async {
    if (when.difference(DateTime.now()).inSeconds < -90) return false;
    return AlarmService.schedule(
      id: id,
      when: when,
      title: title,
      body: body,
      sound: sound,
      kind: (sound == alarmSoundAdhan || prayerSlots.contains(sound))
          ? alarmKindPrayer
          : alarmKindReminder,
      repeat: repeat,
    );
  }

  /// Clears everything and schedules again from the current settings.
  static Future<void> rescheduleAll(Settings s) async {
    if (!_ready) return;
    await _plugin.cancelAll();
    await AlarmService.cancelAll();
    _nativeId = 500;

    // 1) Morning and evening azkar: a daily alarm with the chime.
    if (s.morningOn) {
      await _alarm(10, _nextAt(s.morningMin), 'أذكار الصباح', 'حان وقت أذكار الصباح',
          sound: 'morning', repeat: alarmRepeatDaily);
    }
    if (s.eveningOn) {
      await _alarm(11, _nextAt(s.eveningMin), 'أذكار المساء', 'حان وقت أذكار المساء',
          sound: 'evening', repeat: alarmRepeatDaily);
    }

    // 2) The user's own reminders, also alarm-clock alarms with the chime.
    final today = dayOnly(DateTime.now());
    for (final r in s.reminders.where((r) => r.enabled)) {
      final body = r.body.isEmpty ? 'تذكير' : r.body;
      switch (r.type) {
        case ReminderType.daily:
          await _alarm(_nativeId++, _nextAt(r.minutes), r.title, body,
              repeat: alarmRepeatDaily);
          break;
        case ReminderType.weekly:
          for (final wd in r.weekdays) {
            var d = _nextAt(r.minutes);
            for (var i = 0; i < 8 && d.weekday != wd; i++) {
              d = DateTime(d.year, d.month, d.day + 1, r.minutes ~/ 60, r.minutes % 60);
            }
            await _alarm(_nativeId++, d, r.title, body, repeat: alarmRepeatWeekly);
          }
          break;
        case ReminderType.monthly:
          for (var i = 0; i < 62; i++) {
            final g = addDays(today, i);
            if (r.monthDays.contains(g.day)) {
              await _alarm(_nativeId++,
                  DateTime(g.year, g.month, g.day, r.minutes ~/ 60, r.minutes % 60), r.title, body);
            }
          }
          break;
        case ReminderType.hijri:
          for (var i = 0; i < 95; i++) {
            final g = addDays(today, i);
            if (r.monthDays.contains(hijriFor(g, s.hijriOffset).day)) {
              await _alarm(_nativeId++,
                  DateTime(g.year, g.month, g.day, r.minutes ~/ 60, r.minutes % 60), r.title, body);
            }
          }
          break;
      }
    }

    // 3) Islamic occasions, a few days before.
    if (s.occasionsOn) {
      final before = s.occasionDaysBefore;
      final hits = upcomingOccasions(today, 400, s.hijriOffset, whiteDays: s.whiteDaysOn);
      var n = 0;
      for (final h in hits) {
        final alertDay = addDays(h.date, -before);
        final when = DateTime(alertDay.year, alertDay.month, alertDay.day,
            s.occasionMin ~/ 60, s.occasionMin % 60);
        final String when2 = before == 0
            ? 'اليوم'
            : before == 1
                ? 'غدا'
                : 'بعد ${ar(before)} أيام';
        final ok = await _alarm(_nativeId++, when, 'مناسبة قادمة', '$when2: ${h.title}',
            sound: 'occasion');
        if (ok && ++n >= 40) break;
      }
    }

    // 4) Prayer times for the next days (they change a little every day).
    //    A prayer rings with the adhan; sunrise is not a prayer, so it rings
    //    with the chime like any other reminder.
    var lastDay = today;
    for (var i = 0; i < prayerDaysAhead; i++) {
      final day = addDays(today, i);
      final p = prayersFor(day, s.lat, s.lon);
      final all = p.all;
      for (var k = 0; k < all.length; k++) {
        final e = all[k];
        if (!s.prayerOn(e.key)) continue;
        final name = prayerNames[e.key]!;
        final bool ok;
        if (e.key == 'sunrise') {
          ok = await _alarm(_nativeId++, e.value, 'الشروق',
              'وقت الشروق ${fmtDateTimeOfDay(e.value)}',
              sound: 'sunrise');
        } else {
          ok = await _alarm(
            100000 + i * 10 + k,
            e.value,
            'حان الآن موعد صلاة $name',
            'الصلاة في ${s.cityName}، ${fmtDateTimeOfDay(e.value)}',
            sound: e.key,
          );
        }
        if (ok) lastDay = day;
      }
    }
    await s.setScheduledUntil('${lastDay.year}-${lastDay.month}-${lastDay.day}');
  }

  /// A real test alarm in about one minute, with the reminder chime.
  static Future<TestResult> scheduleTest() async {
    if (!await notificationsAllowed()) {
      await requestNotifications();
      if (!await notificationsAllowed()) return TestResult.notificationsBlocked;
    }
    final ok = await AlarmService.schedule(
      id: 9,
      when: DateTime.now().add(const Duration(seconds: 60)),
      title: 'منبه تجريبي',
      body: 'لو المنبه رن بشاشة إيقاف يبقى شغال تمام',
      sound: 'reminder',
      kind: alarmKindReminder,
    );
    return ok ? TestResult.scheduledExact : TestResult.failed;
  }

  /// Rings the adhan right now, the same way a prayer alarm does.
  static Future<void> showAdhanNow() async {
    await AlarmService.ringNow(
      title: 'حان الآن موعد الصلاة',
      body: 'دي تجربة صوت الأذان',
      sound: alarmSoundAdhan,
      kind: alarmKindPrayer,
    );
  }

  /// Rings the reminder chime right now, the same way a reminder does.
  static Future<void> showChimeNow() async {
    await AlarmService.ringNow(
      title: 'تذكير تجريبي',
      body: 'دي نغمة التذكيرات',
      sound: 'reminder',
      kind: alarmKindReminder,
    );
  }

  static Future<void> showNow() async {
    await _plugin.show(
      id: 8,
      title: 'تنبيه تجريبي',
      body: 'التنبيهات شغالة',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'test',
          'تجربة',
          channelDescription: 'تجربة',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          styleInformation: const BigTextStyleInformation('التنبيهات شغالة'),
          visibility: NotificationVisibility.public,
        ),
      ),
      payload: 'home',
    );
  }
}
