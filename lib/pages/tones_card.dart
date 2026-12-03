import 'package:material_ui/material_ui.dart';
import '../core/alarm_service.dart';
import '../theme.dart';
import '../core/tone_service.dart';

/// One row per kind of alert, each with its own sound: the app's default, a
/// phone ringtone, or any audio file from the phone.
class TonesCard extends StatefulWidget {
  const TonesCard({super.key});
  @override
  State<TonesCard> createState() => _TonesCardState();
}

class _TonesCardState extends State<TonesCard> {
  Map<String, String> _names = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final n = await ToneService.names();
    if (mounted) setState(() => _names = n);
  }

  String _defaultLabel(String slot) =>
      prayerSlots.contains(slot) ? 'الأذان (الأصلي)' : 'نغمة التطبيق (العود)';

  void _say(String t) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _choose(String slot) async {
    final label = toneSlots[slot]!;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('نغمة $label',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.audio_file),
            title: const Text('ملف صوتي من الموبايل', style: TextStyle(fontSize: 17)),
            onTap: () => Navigator.pop(c, 'file'),
          ),
          ListTile(
            leading: const Icon(Icons.music_note),
            title: const Text('نغمة من نغمات الموبايل', style: TextStyle(fontSize: 17)),
            onTap: () => Navigator.pop(c, 'ringtone'),
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: Text('الرجوع للأصلي: ${_defaultLabel(slot)}',
                style: const TextStyle(fontSize: 17)),
            onTap: () => Navigator.pop(c, 'reset'),
          ),
        ]),
      ),
    );
    if (action == null) return;
    if (action == 'reset') {
      await ToneService.clear(slot);
      await _load();
      return;
    }
    final r = action == 'file'
        ? await ToneService.pickFile(slot)
        : await ToneService.pickRingtone(slot);
    if (r == null) return;
    if (r.error != null) {
      _say(switch (r.error) {
        'format' => 'الملف ده مش صوت يقدر الموبايل يشغله. جرّب ملف تاني (mp3 أو m4a أو ogg).',
        'big' => 'الملف كبير أوي. اختار ملف أصغر من ٣٠ ميجا.',
        'nopicker' => 'مفيش تطبيق ملفات على الموبايل يفتح الاختيار.',
        _ => 'مقدرتش أقرا الملف ده. جرّب ملف تاني.',
      });
    } else {
      _say('تم. هيرن بـ ${r.name} من دلوقتي.');
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(children: [
        for (final e in toneSlots.entries) ...[
          ListTile(
            title: Text(e.value, style: const TextStyle(fontSize: 17)),
            subtitle: Text(_names[e.key] ?? _defaultLabel(e.key),
                style: TextStyle(
                    fontSize: 15,
                    color: _names.containsKey(e.key) ? Colors.green.shade800 : kMutedText)),
            trailing: IconButton(
              tooltip: 'سماع',
              iconSize: 30,
              icon: const Icon(Icons.play_circle_outline),
              onPressed: () async {
                await AlarmService.ringNow(
                  title: e.value,
                  body: 'دي تجربة النغمة. دوس إيقاف لما تخلص.',
                  sound: e.key,
                  kind: prayerSlots.contains(e.key) ? alarmKindPrayer : alarmKindReminder,
                );
              },
            ),
            onTap: () => _choose(e.key),
          ),
          const Divider(height: 1),
        ],
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'دوس على أي تنبيه عشان تختار له نغمة أو ملف صوتي من موبايلك. زرار التشغيل بيجرّب النغمة دلوقتي.',
            style: TextStyle(fontSize: 15, height: 1.5, color: kMutedText),
          ),
        ),
      ]),
    );
  }
}
