import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'azkar_repo.dart';
import 'hijri_service.dart';
import 'prayer_service.dart';
import 'settings.dart';
import 'util.dart';

typedef PayloadHandler = void Function(String? payload);

/// Android keeps at most about 500 pending alarms per app, so we stay below it.
const _maxAlarms = 430;
const prayerDaysAhead = 28;

/// Android locks a notification channel's sound and audio usage the first time
/// the channel is created, so the adhan lives on its own versioned channel id.
/// Existing installs get the alarm audio usage through this new channel.
const prayerAdhanChannelId = 'prayer_adhan_v3';
const prayerAdhanChannelName = 'مواقيت الصلاة (أذان)';
/// What happened when the one-minute test was requested, so the UI can be
/// honest instead of promising a notification that can never appear.
enum TestResult { scheduledExact, scheduledInexact, notificationsBlocked, failed }

final AndroidNotificationSound _adhanSound =
    RawResourceAndroidNotificationSound('adhan'); // res/raw/adhan.mp3

class Notifier {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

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
  static NotificationDetails _details(String channel, String channelName, String body,
      {bool loud = true, AndroidNotificationSound? sound}) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        channelName,
        channelDescription: channelName,
        importance: loud ? Importance.max : Importance.high,
        priority: Priority.high,
        category: channel == prayerAdhanChannelId
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        audioAttributesUsage: channel == prayerAdhanChannelId
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        styleInformation: BigTextStyleInformation(body),
        visibility: NotificationVisibility.public,
        sound: sound,
      ),
    );
  }

  static int _id = 100;
  static int _count = 0;
  static AndroidScheduleMode _mode = AndroidScheduleMode.exactAllowWhileIdle;

  static Future<bool> _schedule(
    DateTime when,
    String title,
    String body,
    String channel,
    String channelName,
    String payload, {
    int? fixedId,
    DateTimeComponents? match,
    AndroidNotificationSound? sound,
    AndroidScheduleMode? modeOverride,
  }) async {
    if (_count >= _maxAlarms) return false;
    final t = tz.TZDateTime.from(when, tz.local);
    if (match == null && !t.isAfter(tz.TZDateTime.now(tz.local))) return false;
    final notifId = fixedId ?? _id++;
    final details = _details(channel, channelName, body, sound: sound);
    try {
      await _plugin.zonedSchedule(
        id: notifId,
        scheduledDate: t,
        notificationDetails: details,
        androidScheduleMode: modeOverride ?? _mode,
        title: title,
        body: body,
        payload: payload,
        matchDateTimeComponents: match,
      );
    } on PlatformException {
      // Android throws exact_alarms_not_permitted instead of scheduling when
      // the exact-alarm grant is missing or was revoked. Retry inexact so the
      // reminder still fires instead of vanishing silently.
      try {
        await _plugin.zonedSchedule(
          id: notifId,
          scheduledDate: t,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: title,
          body: body,
          payload: payload,
          matchDateTimeComponents: match,
        );
      } catch (_) {
        return false;
      }
    } catch (_) {
      return false;
    }
    _count++;
    return true;
  }

  static DateTime _nextAt(int minutes, {DateTime? from}) {
    final now = from ?? DateTime.now();
    var d = DateTime(now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
    if (!d.isAfter(now)) d = DateTime(now.year, now.month, now.day + 1, minutes ~/ 60, minutes % 60);
    return d;
  }

  /// Clears everything and schedules again from the current settings.
  static Future<void> rescheduleAll(Settings s) async {
    if (!_ready) return;
    await _plugin.cancelAll();
    _id = 100;
    _count = 0;
    _mode = (await exactAllowed())
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    // 1) Morning and evening azkar: repeat every day at the chosen time.
    if (s.morningOn) {
      await _schedule(_nextAt(s.morningMin), 'أذكار الصباح', 'حان وقت أذكار الصباح، اضغط للقراءة',
          'azkar', 'أذكار الصباح والمساء', 'cat:$morningCategory',
          fixedId: 10, match: DateTimeComponents.time);
    }
    if (s.eveningOn) {
      await _schedule(_nextAt(s.eveningMin), 'أذكار المساء', 'حان وقت أذكار المساء، اضغط للقراءة',
          'azkar', 'أذكار الصباح والمساء', 'cat:$eveningCategory',
          fixedId: 11, match: DateTimeComponents.time);
    }

    // 2) Custom reminders.
    final today = dayOnly(DateTime.now());
    for (final r in s.reminders.where((r) => r.enabled)) {
      final body = r.body.isEmpty ? 'تذكير' : r.body;
      const ch = 'custom';
      const chName = 'تذكيراتي';
      switch (r.type) {
        case ReminderType.daily:
          await _schedule(_nextAt(r.minutes), r.title, body, ch, chName, 'reminder:${r.id}',
              match: DateTimeComponents.time);
          break;
        case ReminderType.weekly:
          for (final wd in r.weekdays) {
            var d = _nextAt(r.minutes);
            for (var i = 0; i < 8 && d.weekday != wd; i++) {
              d = DateTime(d.year, d.month, d.day + 1, r.minutes ~/ 60, r.minutes % 60);
            }
            await _schedule(d, r.title, body, ch, chName, 'reminder:${r.id}',
                match: DateTimeComponents.dayOfWeekAndTime);
          }
          break;
        case ReminderType.monthly:
          for (var i = 0; i < 62; i++) {
            final g = addDays(today, i);
            if (r.monthDays.contains(g.day)) {
              await _schedule(DateTime(g.year, g.month, g.day, r.minutes ~/ 60, r.minutes % 60),
                  r.title, body, ch, chName, 'reminder:${r.id}');
            }
          }
          break;
        case ReminderType.hijri:
          for (var i = 0; i < 95; i++) {
            final g = addDays(today, i);
            if (r.monthDays.contains(hijriFor(g, s.hijriOffset).day)) {
              await _schedule(DateTime(g.year, g.month, g.day, r.minutes ~/ 60, r.minutes % 60),
                  r.title, body, ch, chName, 'reminder:${r.id}');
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
        final ok = await _schedule(when, 'مناسبة قادمة', '$when2: ${h.title}', 'occasions',
            'المناسبات الإسلامية', 'home');
        if (ok && ++n >= 40) break;
      }
    }

    // 4) Prayer times for the next days (they change a little every day).
    var lastDay = today;
    for (var i = 0; i < prayerDaysAhead; i++) {
      final day = addDays(today, i);
      final p = prayersFor(day, s.lat, s.lon);
      for (final e in p.all) {
        if (!s.prayerOn(e.key)) continue;
        final name = prayerNames[e.key]!;
        // Sunrise is not a prayer, so it keeps the plain channel and sound.
        final isSunrise = e.key == 'sunrise';
        final ok = await _schedule(
          e.value,
          isSunrise ? 'الشروق' : 'حان الآن موعد صلاة $name',
          isSunrise
              ? 'وقت الشروق ${fmtDateTimeOfDay(e.value)}'
              : 'الصلاة في ${s.cityName}، ${fmtDateTimeOfDay(e.value)}',
          isSunrise ? 'prayer' : prayerAdhanChannelId,
          isSunrise ? 'مواقيت الصلاة' : prayerAdhanChannelName,
          'home',
          sound: isSunrise ? null : _adhanSound,
        );
        if (ok) lastDay = day;
      }
    }
    await s.setScheduledUntil('${lastDay.year}-${lastDay.month}-${lastDay.day}');
    if (kDebugMode) debugPrint('Scheduled $_count alarms');
  }

  /// A test notification in about one minute. Lock the screen and wait.
  static Future<TestResult> scheduleTest() async {
    if (!await notificationsAllowed()) {
      await requestNotifications();
      if (!await notificationsAllowed()) return TestResult.notificationsBlocked;
    }
    final exact = await exactAllowed();
    final saved = _count;
    _count = 0;
    final ok = await _schedule(
      DateTime.now().add(const Duration(seconds: 60)),
      'تنبيه تجريبي',
      'لو وصلك التنبيه والشاشة مقفولة يبقى المنبه شغال تمام',
      'test',
      'تجربة',
      'home',
      fixedId: 9,
      modeOverride: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
    _count = saved;
    if (!ok) return TestResult.failed;
    return exact ? TestResult.scheduledExact : TestResult.scheduledInexact;
  }

  /// Shows one notification right away on the prayer channel so the adhan
  /// sound can be checked without waiting for a prayer time.
  static Future<void> showAdhanNow() async {
    await _plugin.show(
      id: 7,
      title: 'حان الآن موعد الصلاة',
      body: 'دي تجربة صوت الأذان',
      notificationDetails: _details(
          prayerAdhanChannelId, prayerAdhanChannelName, 'دي تجربة صوت الأذان',
          sound: _adhanSound),
      payload: 'home',
    );
  }

  static Future<void> showNow() async {
    await _plugin.show(
      id: 8,
      title: 'تنبيه تجريبي',
      body: 'التنبيهات شغالة',
      notificationDetails: _details('test', 'تجربة', 'التنبيهات شغالة'),
      payload: 'home',
    );
  }
}
