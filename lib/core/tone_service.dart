import 'package:flutter/services.dart';

/// Which kinds of alert can have their own sound. The first five are the
/// prayers (default sound: the adhan); the rest default to the reminder tone.
const toneSlots = <String, String>{
  'fajr': 'صلاة الفجر',
  'dhuhr': 'صلاة الظهر',
  'asr': 'صلاة العصر',
  'maghrib': 'صلاة المغرب',
  'isha': 'صلاة العشاء',
  'sunrise': 'الشروق',
  'morning': 'أذكار الصباح',
  'evening': 'أذكار المساء',
  'reminder': 'تذكيراتك الخاصة',
  'occasion': 'المناسبات الإسلامية',
};

const prayerSlots = {'fajr', 'dhuhr', 'asr', 'maghrib', 'isha'};

class PickResult {
  final String? name;
  final String? error;
  const PickResult({this.name, this.error});
}

/// Picking a sound from the phone for one kind of alert. The Android side
/// copies the file into the app, so it keeps working after a restart.
class ToneService {
  static const MethodChannel _ch = MethodChannel('halty/tones');

  static Future<Map<String, String>> names() async {
    try {
      final m = await _ch.invokeMethod<Map<Object?, Object?>>('names');
      return {for (final e in (m ?? {}).entries) '${e.key}': '${e.value}'};
    } catch (_) {
      return {};
    }
  }

  static Future<PickResult?> _pick(String method, String slot) async {
    try {
      final m = await _ch.invokeMethod<Map<Object?, Object?>>(method, {'slot': slot});
      if (m == null) return null;
      return PickResult(name: m['name'] as String?, error: m['error'] as String?);
    } catch (_) {
      return const PickResult(error: 'read');
    }
  }

  static Future<PickResult?> pickFile(String slot) => _pick('pickFile', slot);
  static Future<PickResult?> pickRingtone(String slot) => _pick('pickRingtone', slot);

  static Future<void> clear(String slot) async {
    try {
      await _ch.invokeMethod('clear', {'slot': slot});
    } catch (_) {}
  }
}
