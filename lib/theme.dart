import 'package:material_ui/material_ui.dart';

// Palette from the ui-ux-pro-max design system for a religious / spiritual
// product: spiritual violet with a warm gold accent on a soft lavender white.
const kPrimary = Color(0xFF7C3AED);
const kPrimaryDark = Color(0xFF4C1D95);
const kSecondary = Color(0xFFA78BFA);
const kAccent = Color(0xFFA16207); // warm gold, 4.6:1 or better as text
const kBackground = Color(0xFFFAF5FF);
const kForeground = Color(0xFF4C1D95); // text, 10:1 on the background
const kMuted = Color(0xFFECEEF9);
const kBorder = Color(0xFFDDD6FE);
const kMutedText = Color(0xFF475569); // 7:1 on the background

/// Fonts: Noto Naskh Arabic for headings and the azkar text (traditional
/// Arabic, the skill's "Arabic Elegant" pairing), Noto Sans Arabic for the UI.
const kFontSans = 'NotoSansArabic';
const kFontNaskh = 'NotoNaskhArabic';

/// Animation length that respects the phone's "remove animations" setting.
Duration motion(BuildContext context, Duration d) =>
    MediaQuery.of(context).disableAnimations ? Duration.zero : d;

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kPrimary,
    primary: kPrimary,
    onPrimary: Colors.white,
    secondary: kAccent,
    onSecondary: Colors.white,
    surface: kBackground,
    onSurface: kForeground,
    outline: kBorder,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: kFontSans,
    scaffoldBackgroundColor: kBackground,
    appBarTheme: const AppBarTheme(
      backgroundColor: kBackground,
      foregroundColor: kPrimaryDark,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(fontFamily: kFontNaskh, fontSize: 24, fontWeight: FontWeight.bold, color: kPrimaryDark),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: kBorder),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: kSecondary.withValues(alpha: 0.35),
      height: 78,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontFamily: kFontSans, fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: kFontSans, fontSize: 17, fontWeight: FontWeight.bold),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: kFontSans, fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}
