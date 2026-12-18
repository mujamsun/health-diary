import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class C {
  static const primary = Color(0xFF0E7A63);
  static const primaryDark = Color(0xFF0A5C4A);
  static const mint = Color(0xFFE3F2EC);
  static const bg = Color(0xFFF4F6F5);
  static const ink = Color(0xFF1B2420);
  static const sub = Color(0xFF5B6661);
  static const line = Color(0xFFDDE3E0);
  static const lineSoft = Color(0xFFEEF1EF);
  static const border = Color(0xFFCBD3CF);
  static const track = Color(0xFFE3EAE7);
  static const warn = Color(0xFFC2410C);
  static const warnBg = Color(0xFFFDEDE4);
  static const water = Color(0xFF1D6FB8);
  static const waterSoft = Color(0xFF9CC3E6);
  static const white = Color(0xFFFFFFFF);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.primary, primary: C.primary, surface: C.white),
    scaffoldBackgroundColor: C.bg,
  );
  final text = GoogleFonts.notoSansKrTextTheme(base.textTheme).apply(bodyColor: C.ink, displayColor: C.ink);
  OutlineInputBorder ob(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c, width: w));
  return base.copyWith(
    textTheme: text,
    appBarTheme: const AppBarTheme(backgroundColor: C.bg, foregroundColor: C.ink, elevation: 0, scrolledUnderElevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      border: ob(C.border),
      enabledBorder: ob(C.border),
      focusedBorder: ob(C.primary, 2),
      hintStyle: const TextStyle(color: Color(0xFF8A948F)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.primary,
        foregroundColor: C.white,
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.ink,
        minimumSize: const Size(44, 44),
        side: const BorderSide(color: C.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: C.primary)),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
