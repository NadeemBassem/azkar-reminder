import 'package:material_ui/material_ui.dart';
import '../core/prayer_service.dart';
import '../core/settings.dart';
import '../core/util.dart';
import '../main.dart';
import '../theme.dart';

Future<int?> pickTime(BuildContext context, int minutes) async {
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    helpText: 'اختر الوقت',
    cancelText: 'إلغاء',
    confirmText: 'تم',
  );
  return t == null ? null : t.hour * 60 + t.minute;
}

class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final rem = settings.reminders;
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const SizedBox(height: 12),
          const Center(
              child: Text('التذكيرات',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kForeground))),
          const SizedBox(height: 6),
          _head('أذكار الصباح والمساء'),
          Card(
            child: Column(children: [
              _timeRow(context, 'أذكار الصباح', settings.morningOn, settings.morningMin,
                  (v) => settings.morningOn = v, (m) => settings.morningMin = m),
              const Divider(height: 1),
              _timeRow(context, 'أذكار المساء', settings.eveningOn, settings.eveningMin,
                  (v) => settings.eveningOn = v, (m) => settings.eveningMin = m),
            ]),
          ),
          _head('تنبيه مواقيت الصلاة'),
          Card(
            child: Column(children: [
              for (final k in prayerKeys)
                SwitchListTile(
                  title: Text(prayerNames[k]!, style: const TextStyle(fontSize: 19)),
                  value: settings.prayerOn(k),
                  onChanged: (v) => settings.setPrayerOn(k, v),
                ),
            ]),
          ),
          _head('المناسبات الإسلامية'),
          Card(
            child: Column(children: [
              SwitchListTile(
                title: const Text('نبهني قبل المناسبات', style: TextStyle(fontSize: 19)),
                subtitle: const Text('رمضان، العيدين، يوم عرفة، عاشوراء، العشر الأواخر وغيرها'),
                value: settings.occasionsOn,
                onChanged: (v) => settings.occasionsOn = v,
              ),
              if (settings.occasionsOn) ...[
                SwitchListTile(
                  title: const Text('الأيام البيض كل شهر', style: TextStyle(fontSize: 19)),
                  subtitle: const Text('١٣ و١٤ و١٥ من الشهر الهجري'),
                  value: settings.whiteDaysOn,
                  onChanged: (v) => settings.whiteDaysOn = v,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    const Text('قبلها بـ', style: TextStyle(fontSize: 17)),
                    for (final d in [0, 1, 2, 3, 7])
                      ChoiceChip(
                        label: Text(d == 0 ? 'يوم المناسبة' : '${ar(d)} ${d == 1 ? 'يوم' : 'أيام'}',
                            style: const TextStyle(fontSize: 15)),
                        selected: settings.occasionDaysBefore == d,
                        onSelected: (_) => settings.occasionDaysBefore = d,
                      ),
                  ]),
                ),
                ListTile(
                  title: const Text('وقت التنبيه', style: TextStyle(fontSize: 18)),
                  trailing: Text(fmtTime(settings.occasionMin),
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: kForeground)),
                  onTap: () async {
                    final m = await pickTime(context, settings.occasionMin);
                    if (m != null) settings.occasionMin = m;
                  },
                ),
              ],
            ]),
          ),
          _head('تذكيراتي'),
          for (final r in rem) _reminderCard(context, r, rem),
          if (rem.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('مفيش تذكيرات خاصة لسه. اضغط الزرار تحت لإضافة تذكير يومي أو أسبوعي أو شهري أو بالأيام الهجرية.',
                  style: TextStyle(fontSize: 16, height: 1.6)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: FilledButton.icon(
              icon: const Icon(Icons.add_alarm),
              label: const Text('إضافة تذكير'),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ReminderEditPage())),
            ),
          ),
        ]);
      },
    );
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: Text(t, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey.shade900)),
      );

  Widget _timeRow(BuildContext context, String title, bool on, int min, void Function(bool) setOn,
      void Function(int) setMin) {
    return ListTile(
      contentPadding: const EdgeInsets.only(right: 16, left: 8),
      title: Text(title, style: const TextStyle(fontSize: 19)),
      subtitle: InkWell(
        onTap: () async {
          final m = await pickTime(context, min);
          if (m != null) setMin(m);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(fmtTime(min),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: kForeground)),
        ),
      ),
      trailing: Switch(value: on, onChanged: setOn),
    );
  }

  String _describe(Reminder r) {
    switch (r.type) {
      case ReminderType.daily:
        return 'كل يوم';
      case ReminderType.weekly:
        final days = r.weekdays.toList()..sort();
        return 'أسبوعيا: ${days.map((d) => weekdayNames[d]).join('، ')}';
      case ReminderType.monthly:
        final days = r.monthDays.toList()..sort();
        return 'شهريا (ميلادي): ${days.map(ar).join('، ')}';
      case ReminderType.hijri:
        final days = r.monthDays.toList()..sort();
        return 'شهريا (هجري): ${days.map(ar).join('، ')}';
    }
  }

  Widget _reminderCard(BuildContext context, Reminder r, List<Reminder> all) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.only(right: 16, left: 8, top: 4, bottom: 4),
        title: Text(r.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        subtitle: Text('${fmtTime(r.minutes)}  •  ${_describe(r)}', style: const TextStyle(fontSize: 15)),
        trailing: Switch(
          value: r.enabled,
          onChanged: (v) {
            r.enabled = v;
            settings.saveReminders(all);
          },
        ),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => ReminderEditPage(existing: r))),
      ),
    );
  }
}

class ReminderEditPage extends StatefulWidget {
  final Reminder? existing;
  const ReminderEditPage({super.key, this.existing});
  @override
  State<ReminderEditPage> createState() => _ReminderEditPageState();
}

class _ReminderEditPageState extends State<ReminderEditPage> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  late ReminderType _type;
  late int _minutes;
  late Set<int> _weekdays;
  late Set<int> _monthDays;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _title = TextEditingController(text: r?.title ?? '');
    _body = TextEditingController(text: r?.body ?? '');
    _type = r?.type ?? ReminderType.daily;
    _minutes = r?.minutes ?? 9 * 60;
    _weekdays = {...?r?.weekdays};
    _monthDays = {...?r?.monthDays};
  }

  bool get _valid {
    if (_title.text.trim().isEmpty) return false;
    if (_type == ReminderType.weekly && _weekdays.isEmpty) return false;
    if ((_type == ReminderType.monthly || _type == ReminderType.hijri) && _monthDays.isEmpty) {
      return false;
    }
    return true;
  }

  void _save() {
    final list = settings.reminders;
    final r = Reminder(
      id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: _title.text.trim(),
      body: _body.text.trim(),
      type: _type,
      minutes: _minutes,
      weekdays: _weekdays.toList()..sort(),
      monthDays: _monthDays.toList()..sort(),
      enabled: widget.existing?.enabled ?? true,
    );
    final i = list.indexWhere((e) => e.id == r.id);
    if (i >= 0) {
      list[i] = r;
    } else {
      list.add(r);
    }
    settings.saveReminders(list);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final maxDay = _type == ReminderType.hijri ? 30 : 31;
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'تذكير جديد' : 'تعديل التذكير')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          controller: _title,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 19),
          decoration: const InputDecoration(labelText: 'اسم التذكير', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _body,
          style: const TextStyle(fontSize: 17),
          decoration: const InputDecoration(labelText: 'نص إضافي (اختياري)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 18),
        const Text('التكرار', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in const {
            ReminderType.daily: 'يوميا',
            ReminderType.weekly: 'أسبوعيا',
            ReminderType.monthly: 'شهريا (ميلادي)',
            ReminderType.hijri: 'بالتاريخ الهجري',
          }.entries)
            ChoiceChip(
              label: Text(e.value, style: const TextStyle(fontSize: 16)),
              selected: _type == e.key,
              onSelected: (_) => setState(() {
                _type = e.key;
                _monthDays.removeWhere((d) => d > (e.key == ReminderType.hijri ? 30 : 31));
              }),
            ),
        ]),
        const SizedBox(height: 18),
        if (_type == ReminderType.weekly) ...[
          const Text('الأيام', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in [6, 7, 1, 2, 3, 4, 5])
              FilterChip(
                label: Text(weekdayNames[d]!, style: const TextStyle(fontSize: 16)),
                selected: _weekdays.contains(d),
                onSelected: (v) => setState(() => v ? _weekdays.add(d) : _weekdays.remove(d)),
              ),
          ]),
        ],
        if (_type == ReminderType.monthly || _type == ReminderType.hijri) ...[
          Text(
              _type == ReminderType.hijri
                  ? 'أيام الشهر الهجري (مثلا ١٣ و١٤ و١٥ للأيام البيض)'
                  : 'أيام الشهر الميلادي',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var d = 1; d <= maxDay; d++)
              FilterChip(
                showCheckmark: false,
                label: SizedBox(
                    width: 26,
                    child: Text(ar(d), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16))),
                selected: _monthDays.contains(d),
                onSelected: (v) => setState(() => v ? _monthDays.add(d) : _monthDays.remove(d)),
              ),
          ]),
        ],
        const SizedBox(height: 18),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            title: const Text('الوقت', style: TextStyle(fontSize: 18)),
            trailing: Text(fmtTime(_minutes),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: kForeground)),
            onTap: () async {
              final m = await pickTime(context, _minutes);
              if (m != null) setState(() => _minutes = m);
            },
          ),
        ),
        const SizedBox(height: 22),
        FilledButton(onPressed: _valid ? _save : null, child: const Text('حفظ')),
        if (widget.existing != null) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
            onPressed: () {
              final list = settings.reminders..removeWhere((e) => e.id == widget.existing!.id);
              settings.saveReminders(list);
              Navigator.pop(context);
            },
            child: const Text('حذف التذكير'),
          ),
        ],
      ]),
    );
  }
}
