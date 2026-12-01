import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/alarm_service.dart';
import '../core/cities.dart';
import '../core/notification_service.dart';
import '../core/util.dart';
import '../main.dart';
import '../theme.dart';
import 'tones_card.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> with WidgetsBindingObserver {
  bool _locating = false;
  String? _msg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from a system settings page: refresh the permission icons.
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  Future<void> _gps() async {
    setState(() {
      _locating = true;
      _msg = null;
    });
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        setState(() => _msg = 'مفيش إذن للموقع. اختار مدينتك من القائمة بدلا منه.');
      } else {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)),
        );
        settings.setLocation('موقعي الحالي', pos.latitude, pos.longitude);
        setState(() => _msg = 'تم تحديد موقعك.');
      }
    } catch (_) {
      setState(() => _msg = 'مقدرتش أحدد الموقع. تأكد إن الموقع (GPS) شغال أو اختار مدينتك.');
    }
    if (mounted) setState(() => _locating = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final until = settings.scheduledUntil;
        return ListView(padding: const EdgeInsets.only(bottom: 30), children: [
          const SizedBox(height: 12),
          const Center(
              child: Text('الإعدادات',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kGreen))),
          _head('حجم الخط'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                const Text('سبحان الله وبحمده، سبحان الله العظيم',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Amiri', fontSize: 22, height: 1.8)),
                Row(children: [
                  const Text('أ', style: TextStyle(fontSize: 14)),
                  Expanded(
                    child: Slider(
                      min: 1.0,
                      max: 2.0,
                      divisions: 10,
                      value: settings.fontScale.clamp(1.0, 2.0),
                      onChanged: (v) => settings.fontScale = v,
                    ),
                  ),
                  const Text('أ', style: TextStyle(fontSize: 26)),
                ]),
              ]),
            ),
          ),
          _head('المكان (لمواقيت الصلاة)'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                DropdownButtonFormField<String>(
                  initialValue: cities.any((c) => c.name == settings.cityName) ? settings.cityName : null,
                  hint: Text(settings.cityName),
                  isExpanded: true,
                  decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'المدينة'),
                  style: const TextStyle(fontSize: 19, color: Colors.black, fontFamily: 'Cairo'),
                  items: [for (final c in cities) DropdownMenuItem(value: c.name, child: Text(c.name))],
                  onChanged: (v) {
                    final c = cities.firstWhere((e) => e.name == v);
                    settings.setLocation(c.name, c.lat, c.lon);
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _locating ? null : _gps,
                  icon: _locating
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location),
                  label: const Text('حدد موقعي بالـ GPS'),
                ),
                if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!)),
                const SizedBox(height: 8),
                Text('طريقة الحساب: الهيئة المصرية العامة للمساحة. بتتحسب على الموبايل من غير نت.',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
              ]),
            ),
          ),
          _head('تعديل التاريخ الهجري'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton.filledTonal(
                    iconSize: 30,
                    onPressed: settings.hijriOffset > -1 ? () => settings.hijriOffset--: null,
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 130,
                    child: Text(
                      settings.hijriOffset == 0
                          ? 'بدون تعديل'
                          : '${settings.hijriOffset > 0 ? '+' : '-'}${ar(settings.hijriOffset.abs())} يوم',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton.filledTonal(
                    iconSize: 30,
                    onPressed: settings.hijriOffset < 1 ? () => settings.hijriOffset++ : null,
                    icon: const Icon(Icons.add),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  'التاريخ الهجري محسوب بتقويم أم القرى وممكن يختلف يوم عن رؤية دار الإفتاء المصرية. لو اختلف عندك غيّره من هنا.',
                  style: TextStyle(fontSize: 14, height: 1.5, color: Colors.grey.shade700),
                ),
              ]),
            ),
          ),
          _head('التأكد إن التنبيهات هتشتغل'),
          Card(
            child: Column(children: [
              _permTile('الإشعارات', Notifier.notificationsAllowed, Notifier.requestNotifications),
              const Divider(height: 1),
              _permTile('المنبهات الدقيقة (ميعاد التنبيه بالظبط)', Notifier.exactAllowed, Notifier.requestExact),
              const Divider(height: 1),
              _permTile('العمل في الخلفية (إيقاف توفير البطارية للتطبيق)',
                  () async => await Permission.ignoreBatteryOptimizations.isGranted,
                  () async => await Permission.ignoreBatteryOptimizations.request()),
              const Divider(height: 1),
              _fullScreenTile(),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final result = await Notifier.scheduleTest();
                      if (!context.mounted) return;
                      switch (result) {
                        case TestResult.scheduledExact:
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              duration: Duration(seconds: 6),
                              content: Text(
                                  'بعد دقيقة هيشتغل منبه بنغمة التذكير وشاشة فيها زرار إيقاف. اقفل الشاشة واستنى.')));
                        case TestResult.scheduledInexact:
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              duration: Duration(seconds: 8),
                              content: Text(
                                  'التنبيه اتسجل، بس إذن "المنبهات الدقيقة" مقفول، فممكن يتأخر دقائق لما الشاشة تكون مقفولة. دوس "السماح" فوق عشان ييجي في ميعاده بالظبط.')));
                        case TestResult.notificationsBlocked:
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              duration: const Duration(seconds: 8),
                              content: const Text(
                                  'إذن الإشعارات مقفول من النظام، فمفيش أي تنبيه هيظهر خالص. افتح إعدادات التطبيق واسمح بالإشعارات.'),
                              action: SnackBarAction(
                                  label: 'فتح الإعدادات', onPressed: openAppSettings)));
                        case TestResult.failed:
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text(
                                  'التنبيه مااتسجلش. جرّب "إظهار تنبيه الآن" وتأكد من الأذونات فوق.')));
                      }
                    },
                    icon: const Icon(Icons.alarm),
                    label: const Text('منبه تجريبي بعد دقيقة'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: Notifier.showNow,
                    icon: const Icon(Icons.notifications_active),
                    label: const Text('إظهار تنبيه الآن'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Notifier.showAdhanNow();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          duration: Duration(seconds: 6),
                          content: Text('الأذان بيرن دلوقتي. دوس إيقاف في الشاشة اللي فتحت.')));
                    },
                    icon: const Icon(Icons.volume_up),
                    label: const Text('تجربة الأذان دلوقتي'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Notifier.showChimeNow();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          duration: Duration(seconds: 6),
                          content: Text('نغمة التذكير بترن دلوقتي. دوس إيقاف في الشاشة اللي فتحت.')));
                    },
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('تجربة نغمة التذكير دلوقتي'),
                  ),
                ]),
              ),
            ]),
          ),
          _head('نغمة كل تنبيه'),
          const TonesCard(),
          _head('معلومات'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'نصوص الأذكار من كتاب حصن المسلم للشيخ سعيد بن علي بن وهف القحطاني.\n'
                '${until == null ? '' : 'مواقيت الصلاة مجدولة حتى $until (افتح التطبيق مرة كل أسبوعين عشان تتجدد).\n'}'
                'صوت الأذان: تسجيل أذان كامل (حوالي ٣ دقايق و٤٠ ثانية) مضاف باختيار صاحب التطبيق.\n'
                'الصلاة بترن بالأذان، وباقي التذكيرات (أذكار الصباح والمساء، تذكيراتك، المناسبات، الشروق) بترن بنغمة تذكير قصيرة.\n'
                'كلهم بيشتغلوا كمنبه حقيقي: شاشة فيها زرار إيقاف وذكرني مرة أخرى، والصوت على قناة المنبه (بيشتغل حتى لو الموبايل صامت)، والرنين بيقف لوحده بعد ١٠ دقايق.\n'
                'النسخة ١٫٦٫١',
                style: TextStyle(fontSize: 14, height: 1.7, color: Colors.grey.shade800),
              ),
            ),
          ),
        ]);
      },
    );
  }

  Widget _fullScreenTile() {
    return FutureBuilder<bool>(
      future: AlarmService.canUseFullScreenIntent(),
      builder: (context, snap) {
        final ok = snap.data ?? true;
        return ListTile(
          title: const Text('شاشة المنبه تفتح فوق شاشة القفل',
              style: TextStyle(fontSize: 16)),
          subtitle: Text(
            ok
                ? 'مسموح. المنبه هيصحى على شاشة فيها زرار إيقاف.'
                : 'أندرويد ١٤+ بيطلب الإذن ده منك بنفسك. من غيره الأذان هيرن وبرضه هيجيلك إشعار بزرار إيقاف، بس الشاشة مش هتفتح لوحدها.',
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
          leading: Icon(ok ? Icons.check_circle : Icons.warning_amber_rounded,
              color: ok ? Colors.green.shade700 : Colors.orange.shade800, size: 30),
          trailing: ok
              ? null
              : FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(70, 44)),
                  onPressed: () async {
                    await AlarmService.openFullScreenIntentSettings();
                  },
                  child: const Text('السماح')),
        );
      },
    );
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: Text(t, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey.shade800)),
      );

  Widget _permTile(String title, Future<bool> Function() check, Future<void> Function() request) {
    return FutureBuilder<bool>(
      future: check(),
      builder: (context, snap) {
        final ok = snap.data ?? false;
        return ListTile(
          title: Text(title, style: const TextStyle(fontSize: 16)),
          leading: Icon(ok ? Icons.check_circle : Icons.error_outline,
              color: ok ? Colors.green.shade700 : Colors.orange.shade800, size: 30),
          trailing: ok
              ? null
              : FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(70, 44)),
                  onPressed: () async {
                    await request();
                    await Future.delayed(const Duration(milliseconds: 800));
                    var ok = await check();
                    if (!ok && mounted) {
                      // The system prompt can be permanently dismissed; the
                      // only way left is the app's system settings page.
                      await openAppSettings();
                      await Future.delayed(const Duration(seconds: 1));
                      ok = await check();
                    }
                    if (ok) await Notifier.rescheduleAll(settings);
                    if (mounted) setState(() {});
                  },
                  child: const Text('السماح')),
        );
      },
    );
  }
}
