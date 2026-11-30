import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../core/alarm_service.dart';
import '../core/hijri_service.dart';
import '../core/notification_service.dart';
import '../core/prayer_service.dart';
import '../core/util.dart';
import '../main.dart';
import '../theme.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Timer? _t;
  bool _notifOk = true, _exactOk = true, _fsiOk = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _t = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
    settings.addListener(_rebuild);
    _checkPerms();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _checkPerms() async {
    final n = await Notifier.notificationsAllowed();
    final e = await Notifier.exactAllowed();
    final f = await AlarmService.canUseFullScreenIntent();
    if (!mounted) return;
    setState(() {
      _notifOk = n;
      _exactOk = e;
      _fsiOk = f;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPerms();
  }

  @override
  void dispose() {
    _t?.cancel();
    settings.removeListener(_rebuild);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String _until(DateTime t) {
    final d = t.difference(DateTime.now());
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (d.inMinutes < 1) return 'الآن';
    if (h == 0) return 'بعد ${ar(m)} دقيقة';
    return 'بعد ${ar(h)} ساعة و${ar(m)} دقيقة';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = dayOnly(now);
    final h = hijriFor(today, settings.hijriOffset);
    final todayP = prayersFor(today, settings.lat, settings.lon);
    final tomorrowP = prayersFor(addDays(today, 1), settings.lat, settings.lon);

    final all = todayP.all.where((e) => e.key != 'sunrise').toList();
    MapEntry<String, DateTime>? next;
    for (final e in all) {
      if (e.value.isAfter(now)) {
        next = e;
        break;
      }
    }
    next ??= MapEntry('fajr', tomorrowP.fajr);

    final occ = upcomingOccasions(today, 400, settings.hijriOffset, whiteDays: false)
        .take(3)
        .toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const SizedBox(height: 12),
        if (!_notifOk || !_exactOk || !_fsiOk) _permBanner(),
        // Date card
        Card(
          color: kGreen,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(children: [
              Text(weekdayNames[today.weekday]!,
                  style: const TextStyle(color: Colors.white70, fontSize: 18)),
              const SizedBox(height: 4),
              Text(h.text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('${ar(today.day)}/${ar(today.month)}/${ar(today.year)} م',
                  style: const TextStyle(color: Colors.white70, fontSize: 17)),
              if (settings.hijriOffset != 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'التاريخ معدّل ${settings.hijriOffset > 0 ? '+' : '-'}${ar(settings.hijriOffset.abs())} يوم',
                    style: const TextStyle(color: Color(0xFFE8C46E), fontSize: 14),
                  ),
                ),
            ]),
          ),
        ),
        // Next prayer
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Text('الصلاة القادمة', style: TextStyle(color: Colors.grey.shade700, fontSize: 16)),
              const SizedBox(height: 6),
              Text('${prayerNames[next.key]}  ${fmtDateTimeOfDay(next.value)}',
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: kGreen)),
              const SizedBox(height: 4),
              Text(_until(next.value), style: const TextStyle(fontSize: 18)),
              const SizedBox(height: 4),
              Text(settings.cityName, style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
            ]),
          ),
        ),
        // Today prayers
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Column(children: [
              for (final e in todayP.all)
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: e.key == next.key && e.value == next.value
                        ? kGreen.withValues(alpha: 0.10)
                        : null,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(children: [
                    Text(prayerNames[e.key]!,
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: e.key == 'sunrise' ? FontWeight.normal : FontWeight.w600,
                            color: e.key == 'sunrise' ? Colors.grey.shade700 : null)),
                    const Spacer(),
                    Text(fmtDateTimeOfDay(e.value), style: const TextStyle(fontSize: 20)),
                  ]),
                ),
            ]),
          ),
        ),
        // Occasions
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: Text('المناسبات القادمة',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey.shade800)),
        ),
        for (final o in occ)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              leading: const Icon(Icons.nightlight_round, color: kGold, size: 32),
              title: Text(o.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              subtitle: Text(
                '${hijriFor(o.date, settings.hijriOffset).text}  •  بعد ${ar(o.date.difference(today).inDays)} يوم',
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
      ],
    );
  }

  Widget _permBanner() => Card(
        color: const Color(0xFFFFF1D6),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('التنبيهات محتاجة إذن',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(
              !_notifOk
                  ? 'اسمح للتطبيق بإظهار الإشعارات عشان توصلك الأذكار والمواقيت.'
                  : !_fsiOk
                      ? 'اسمح بشاشة المنبه الكاملة عشان المنبه يفتح شاشة إيقاف لوحده وقت الصلاة.'
                      : 'اسمح بالمنبهات الدقيقة عشان التنبيه يوصل في ميعاده بالظبط.',
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                if (!_notifOk) {
                  await Notifier.requestNotifications();
                } else if (!_fsiOk) {
                  await AlarmService.openFullScreenIntentSettings();
                } else {
                  await Notifier.requestExact();
                }
                await Future.delayed(const Duration(seconds: 1));
                _checkPerms();
              },
              child: const Text('السماح'),
            ),
          ]),
        ),
      );
}
