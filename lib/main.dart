import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'core/azkar_repo.dart';
import 'core/notification_service.dart';
import 'core/settings.dart';
import 'pages/azkar_page.dart';
import 'pages/home_page.dart';
import 'pages/reminders_page.dart';
import 'pages/settings_page.dart';
import 'theme.dart';

final navKey = GlobalKey<NavigatorState>();
late Settings settings;
late AzkarRepo repo;
late AzkarStore store;

void handlePayload(String? payload) {
  if (payload == null || !payload.startsWith('cat:')) return;
  final idx = int.tryParse(payload.substring(4));
  if (idx == null || idx < 0 || idx >= repo.categories.length) return;
  navKey.currentState?.push(MaterialPageRoute(
    builder: (_) => AzkarDetailPage(category: repo.categories[idx]),
  ));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  settings = await Settings.load();
  repo = await AzkarRepo.load();
  store = await AzkarStore.load();
  await Notifier.init(handlePayload);
  runApp(const AzkarApp());
}

class AzkarApp extends StatefulWidget {
  const AzkarApp({super.key});
  @override
  State<AzkarApp> createState() => _AzkarAppState();
}

class _AzkarAppState extends State<AzkarApp> with WidgetsBindingObserver {
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    settings.addListener(_onSettings);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Notifier.requestNotifications();
      await Notifier.rescheduleAll(settings);
      final p = await Notifier.launchPayload();
      handlePayload(p);
    });
  }

  void _onSettings() {
    if (_dirty) return;
    _dirty = true;
    // Wait a moment so quick changes (slider, switches) schedule only once.
    Future.delayed(const Duration(seconds: 2), () async {
      _dirty = false;
      await Notifier.rescheduleAll(settings);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) Notifier.rescheduleAll(settings);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    settings.removeListener(_onSettings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => MaterialApp(
        navigatorKey: navKey,
        debugShowCheckedModeBanner: false,
        title: 'هالتـي - Halaty',
        theme: buildTheme(),
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(
                    (settings.fontScale * mq.textScaler.scale(1.0)).clamp(0.9, 2.2).toDouble())),
              child: child!,
            ),
          );
        },
        home: const Shell(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) {
    const pages = [HomePage(), AzkarPage(), RemindersPage(), SettingsPage()];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            // Keep lines readable on tablets and in landscape.
            constraints: const BoxConstraints(maxWidth: 680),
            child: IndexedStack(index: _i, children: pages),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'أذكاري'),
          NavigationDestination(icon: Icon(Icons.alarm_outlined), selectedIcon: Icon(Icons.alarm), label: 'التذكيرات'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'الإعدادات'),
        ],
      ),
    );
  }
}
