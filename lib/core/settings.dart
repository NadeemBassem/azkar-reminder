import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cities.dart';

enum ReminderType { daily, weekly, monthly, hijri }

class Reminder {
  String id;
  String title;
  String body;
  ReminderType type;
  int minutes; // minutes after midnight
  List<int> weekdays; // 1=Mon ... 7=Sun
  List<int> monthDays; // Gregorian or Hijri day numbers
  bool enabled;

  Reminder({
    required this.id,
    required this.title,
    this.body = '',
    this.type = ReminderType.daily,
    this.minutes = 9 * 60,
    List<int>? weekdays,
    List<int>? monthDays,
    this.enabled = true,
  })  : weekdays = weekdays ?? [],
        monthDays = monthDays ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'type': type.name,
        'minutes': minutes,
        'weekdays': weekdays,
        'monthDays': monthDays,
        'enabled': enabled,
      };

  factory Reminder.fromJson(Map<String, dynamic> j) => Reminder(
        id: j['id'] as String,
        title: j['title'] as String,
        body: (j['body'] ?? '') as String,
        type: ReminderType.values.firstWhere((t) => t.name == j['type'],
            orElse: () => ReminderType.daily),
        minutes: j['minutes'] as int,
        weekdays: List<int>.from(j['weekdays'] ?? const []),
        monthDays: List<int>.from(j['monthDays'] ?? const []),
        enabled: (j['enabled'] ?? true) as bool,
      );
}

const prayerKeys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha', 'sunrise'];

class Settings extends ChangeNotifier {
  final SharedPreferences _p;
  Settings._(this._p);

  static Future<Settings> load() async =>
      Settings._(await SharedPreferences.getInstance());

  // Font scale, 1.0 - 2.0
  double get fontScale => _p.getDouble('fontScale') ?? 1.25;
  set fontScale(double v) => _set(() => _p.setDouble('fontScale', v));

  // Location
  String get cityName => _p.getString('cityName') ?? cities.first.name;
  double get lat => _p.getDouble('lat') ?? cities.first.lat;
  double get lon => _p.getDouble('lon') ?? cities.first.lon;
  void setLocation(String name, double lat, double lon) => _set(() {
        _p.setString('cityName', name);
        _p.setDouble('lat', lat);
        _p.setDouble('lon', lon);
      });

  // Hijri day adjustment: -1, 0 or +1
  int get hijriOffset => _p.getInt('hijriOffset') ?? 0;
  set hijriOffset(int v) => _set(() => _p.setInt('hijriOffset', v.clamp(-2, 2)));

  // Prayers
  bool prayerOn(String k) => _p.getBool('prayer_$k') ?? (k != 'sunrise');
  void setPrayerOn(String k, bool v) => _set(() => _p.setBool('prayer_$k', v));

  // Morning and evening azkar
  bool get morningOn => _p.getBool('morningOn') ?? true;
  set morningOn(bool v) => _set(() => _p.setBool('morningOn', v));
  int get morningMin => _p.getInt('morningMin') ?? 6 * 60;
  set morningMin(int v) => _set(() => _p.setInt('morningMin', v));
  bool get eveningOn => _p.getBool('eveningOn') ?? true;
  set eveningOn(bool v) => _set(() => _p.setBool('eveningOn', v));
  int get eveningMin => _p.getInt('eveningMin') ?? 17 * 60;
  set eveningMin(int v) => _set(() => _p.setInt('eveningMin', v));

  // Occasions
  bool get occasionsOn => _p.getBool('occasionsOn') ?? true;
  set occasionsOn(bool v) => _set(() => _p.setBool('occasionsOn', v));
  bool get whiteDaysOn => _p.getBool('whiteDaysOn') ?? true;
  set whiteDaysOn(bool v) => _set(() => _p.setBool('whiteDaysOn', v));
  int get occasionDaysBefore => _p.getInt('occasionDaysBefore') ?? 1;
  set occasionDaysBefore(int v) => _set(() => _p.setInt('occasionDaysBefore', v));
  int get occasionMin => _p.getInt('occasionMin') ?? 9 * 60;
  set occasionMin(int v) => _set(() => _p.setInt('occasionMin', v));

  // Custom reminders
  List<Reminder> get reminders {
    final raw = _p.getString('reminders');
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Reminder.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  void saveReminders(List<Reminder> list) => _set(() =>
      _p.setString('reminders', jsonEncode(list.map((r) => r.toJson()).toList())));

  // Scheduling horizon info (shown in settings)
  String? get scheduledUntil => _p.getString('scheduledUntil');
  Future<void> setScheduledUntil(String v) => _p.setString('scheduledUntil', v);

  void _set(void Function() f) {
    f();
    notifyListeners();
  }
}
