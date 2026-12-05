import 'package:material_ui/material_ui.dart';

/// Admin look inspired by Shopify Polaris: neutral grey canvas, white cards,
/// dark primary buttons, green accent and soft status badges.
class AppColors {
  static const canvas = Color(0xFFF1F1F1);
  static const sidebar = Color(0xFFEBEBEB);
  static const surface = Colors.white;
  static const border = Color(0xFFE3E3E3);
  static const text = Color(0xFF303030);
  static const subdued = Color(0xFF616161);
  static const primary = Color(0xFF303030);
  static const accent = Color(0xFF008060);
  static const critical = Color(0xFFC70A24);

  static const successBg = Color(0xFFCDFEE1), successFg = Color(0xFF0C5132);
  static const infoBg = Color(0xFFE0F0FF), infoFg = Color(0xFF00527C);
  static const warningBg = Color(0xFFFFF1E3), warningFg = Color(0xFF5E4200);
  static const attentionBg = Color(0xFFFFEF9D), attentionFg = Color(0xFF4F4700);
  static const criticalBg = Color(0xFFFEE9E8), criticalFg = Color(0xFF8E0B21);
  static const neutralBg = Color(0xFFE3E3E3), neutralFg = Color(0xFF303030);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    surface: AppColors.surface,
    error: AppColors.critical,
  );
  const radius = BorderRadius.all(Radius.circular(10));
  final outline = OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: Color(0xFF8A8A8A)));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.canvas,
    dividerColor: AppColors.border,
    visualDensity: VisualDensity.standard,
    textTheme: const TextTheme(
      headlineSmall: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.text),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text),
      titleSmall: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text),
      bodyMedium: TextStyle(fontSize: 13.5, color: AppColors.text),
      bodySmall: TextStyle(fontSize: 12, color: AppColors.subdued),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      titleTextStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12)), side: BorderSide(color: AppColors.border)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(borderSide: const BorderSide(color: AppColors.text, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: radius),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        side: const BorderSide(color: Color(0xFFB5B5B5)),
        shape: const RoundedRectangleBorder(borderRadius: radius),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
    ),
    chipTheme: const ChipThemeData(shape: StadiumBorder(), side: BorderSide(color: AppColors.border)),
    navigationRailTheme: const NavigationRailThemeData(backgroundColor: AppColors.sidebar),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)))),
  );
}
