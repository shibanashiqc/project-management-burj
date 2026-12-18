import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers.dart';

/// Semantic colour tokens for light and dark themes.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.sidebar,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.muted,
    required this.faint,
    required this.brand,
    required this.brandSoft,
    required this.onBrand,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.violet,
    required this.violetSoft,
    required this.neutralSoft,
    required this.shadow,
  });

  final Color bg, surface, surfaceAlt, sidebar, border, borderStrong;
  final Color text, muted, faint;
  final Color brand, brandSoft, onBrand;
  final Color success, successSoft, warning, warningSoft, danger, dangerSoft, info, infoSoft, violet, violetSoft, neutralSoft;
  final Color shadow;

  /// Polaris-style tokens: grey canvas, white cards, near-black primary, blue accent.
  static const light = Palette(
    bg: Color(0xFFF1F1F1),
    surface: Colors.white,
    surfaceAlt: Color(0xFFF7F7F7),
    sidebar: Color(0xFFEBEBEB),
    border: Color(0xFFE3E3E3),
    borderStrong: Color(0xFF8A8A8A),
    text: Color(0xFF303030),
    muted: Color(0xFF616161),
    faint: Color(0xFF8A8A8A),
    brand: Color(0xFF005BD3),
    brandSoft: Color(0xFFEAF4FF),
    onBrand: Colors.white,
    success: Color(0xFF29845A),
    successSoft: Color(0xFFCDFEE1),
    warning: Color(0xFFB28400),
    warningSoft: Color(0xFFFFEF9D),
    danger: Color(0xFFC70A24),
    dangerSoft: Color(0xFFFED1D7),
    info: Color(0xFF00527C),
    infoSoft: Color(0xFFE0F0FF),
    violet: Color(0xFF7126FF),
    violetSoft: Color(0xFFF1E7FF),
    neutralSoft: Color(0xFFE3E3E3),
    shadow: Color(0x241A1A1A),
  );

  static const dark = Palette(
    bg: Color(0xFF1A1A1A),
    surface: Color(0xFF262626),
    surfaceAlt: Color(0xFF2E2E2E),
    sidebar: Color(0xFF1F1F1F),
    border: Color(0xFF383838),
    borderStrong: Color(0xFF6B6B6B),
    text: Color(0xFFF1F1F1),
    muted: Color(0xFFB5B5B5),
    faint: Color(0xFF8A8A8A),
    brand: Color(0xFF4B9CFF),
    brandSoft: Color(0xFF0B2A4F),
    onBrand: Color(0xFF1A1A1A),
    success: Color(0xFF4BD48D),
    successSoft: Color(0xFF0C3D26),
    warning: Color(0xFFFFD84D),
    warningSoft: Color(0xFF3D3300),
    danger: Color(0xFFFF6B7D),
    dangerSoft: Color(0xFF4A0E17),
    info: Color(0xFF7CC4FF),
    infoSoft: Color(0xFF0C2E47),
    violet: Color(0xFFB794FF),
    violetSoft: Color(0xFF2E1A55),
    neutralSoft: Color(0xFF3A3A3A),
    shadow: Color(0x66000000),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) {
    if (other is! Palette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      bg: l(bg, other.bg), surface: l(surface, other.surface), surfaceAlt: l(surfaceAlt, other.surfaceAlt), sidebar: l(sidebar, other.sidebar),
      border: l(border, other.border), borderStrong: l(borderStrong, other.borderStrong), text: l(text, other.text), muted: l(muted, other.muted),
      faint: l(faint, other.faint), brand: l(brand, other.brand), brandSoft: l(brandSoft, other.brandSoft), onBrand: l(onBrand, other.onBrand),
      success: l(success, other.success), successSoft: l(successSoft, other.successSoft), warning: l(warning, other.warning),
      warningSoft: l(warningSoft, other.warningSoft), danger: l(danger, other.danger), dangerSoft: l(dangerSoft, other.dangerSoft),
      info: l(info, other.info), infoSoft: l(infoSoft, other.infoSoft), violet: l(violet, other.violet), violetSoft: l(violetSoft, other.violetSoft),
      neutralSoft: l(neutralSoft, other.neutralSoft), shadow: l(shadow, other.shadow),
    );
  }
}

extension PaletteX on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>()!;
  TextTheme get tt => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

/// Spacing and radius scale.
class S {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0;
  static const radius = 12.0, radiusSm = 8.0, radiusLg = 16.0;
}

/// [touch] gives phones larger controls (40px buttons and fields); desktop uses
/// the compact 32px Polaris sizes.
ThemeData buildTheme(Brightness brightness, {bool touch = false}) {
  final ctl = touch ? 40.0 : 32.0;
  final p = brightness == Brightness.dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme.fromSeed(seedColor: p.brand, brightness: brightness).copyWith(
    primary: p.brand,
    onPrimary: p.onBrand,
    surface: p.surface,
    onSurface: p.text,
    error: p.danger,
    outline: p.borderStrong,
    outlineVariant: p.border,
    surfaceContainerHighest: p.surfaceAlt,
  );
  TextStyle t(double size, FontWeight w, Color c, {double? h, double ls = 0}) =>
      TextStyle(fontFamily: 'Inter', fontSize: size, fontWeight: w, color: c, height: h, letterSpacing: ls);
  final radius = BorderRadius.circular(S.radiusSm);
  OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c, width: w));

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'Inter',
    colorScheme: scheme,
    extensions: [p],
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.surface,
    dividerColor: p.border,
    dividerTheme: DividerThemeData(color: p.border, space: 1, thickness: 1),
    splashFactory: NoSplash.splashFactory,
    hoverColor: p.text.withValues(alpha: 0.04),
    textTheme: TextTheme(
      displaySmall: t(30, FontWeight.w700, p.text, h: 1.2, ls: -0.6),
      headlineMedium: t(24, FontWeight.w700, p.text, h: 1.25, ls: -0.4),
      headlineSmall: t(20, FontWeight.w700, p.text, h: 1.3, ls: -0.2),
      titleLarge: t(16, FontWeight.w600, p.text),
      titleMedium: t(14, FontWeight.w600, p.text),
      titleSmall: t(13, FontWeight.w600, p.text),
      bodyLarge: t(14, FontWeight.w400, p.text, h: 1.45),
      bodyMedium: t(13, FontWeight.w400, p.text, h: 1.45),
      bodySmall: t(12, FontWeight.w400, p.muted, h: 1.4),
      labelLarge: t(13, FontWeight.w600, p.text),
      labelMedium: t(12, FontWeight.w500, p.muted),
      labelSmall: t(12, FontWeight.w500, p.muted),
    ),
    iconTheme: IconThemeData(color: p.muted, size: 18),
    appBarTheme: AppBarTheme(
      backgroundColor: p.surface,
      foregroundColor: p.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: t(16, FontWeight.w600, p.text),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(S.radius), side: BorderSide(color: p.border)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: brightness == Brightness.dark ? p.surfaceAlt : const Color(0xFFFDFDFD),
      hoverColor: Colors.transparent,
      hintStyle: t(13, FontWeight.w400, p.faint),
      labelStyle: t(13, FontWeight.w400, p.text),
      errorStyle: t(12.5, FontWeight.w500, p.danger),
      border: ob(p.borderStrong),
      enabledBorder: ob(p.borderStrong),
      disabledBorder: ob(p.border),
      focusedBorder: ob(brightness == Brightness.dark ? p.brand : const Color(0xFF005BD3), 2),
      errorBorder: ob(p.danger),
      focusedErrorBorder: ob(p.danger, 2),
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: touch ? 11 : 7),
      prefixIconColor: p.muted,
      suffixIconColor: p.muted,
      prefixIconConstraints: BoxConstraints(minWidth: 34, minHeight: ctl - 2),
      suffixIconConstraints: BoxConstraints(minWidth: 34, minHeight: ctl - 2),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(textStyle: t(13, FontWeight.w400, p.text)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white70,
        textStyle: t(13, FontWeight.w600, Colors.white),
        shape: RoundedRectangleBorder(borderRadius: radius),
        padding: EdgeInsets.symmetric(horizontal: touch ? 16 : 12, vertical: 0),
        minimumSize: Size(0, ctl),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        elevation: 0,
        backgroundBuilder: polarisPrimaryBackground,
      ).copyWith(overlayColor: const WidgetStatePropertyAll(Colors.transparent)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        backgroundColor: Colors.transparent,
        textStyle: t(13, FontWeight.w600, p.text),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: radius),
        padding: EdgeInsets.symmetric(horizontal: touch ? 14 : 12, vertical: 0),
        minimumSize: Size(0, ctl),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundBuilder: polarisSecondaryBackground,
      ).copyWith(overlayColor: const WidgetStatePropertyAll(Colors.transparent)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.brand,
        textStyle: t(13, FontWeight.w600, p.brand),
        shape: RoundedRectangleBorder(borderRadius: radius),
        minimumSize: Size(0, ctl),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: p.muted, shape: RoundedRectangleBorder(borderRadius: radius), minimumSize: Size(ctl, ctl), padding: EdgeInsets.zero),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: Size(0, ctl),
        textStyle: t(13, FontWeight.w600, p.text),
        selectedBackgroundColor: p.neutralSoft,
        selectedForegroundColor: p.text,
        foregroundColor: p.muted,
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: radius),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.brandSoft,
      side: BorderSide(color: p.border),
      labelStyle: t(12.5, FontWeight.w500, p.text),
      secondaryLabelStyle: t(12.5, FontWeight.w600, p.brand),
      checkmarkColor: p.brand,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.text,
      unselectedLabelColor: p.muted,
      labelStyle: t(13, FontWeight.w600, p.text),
      unselectedLabelStyle: t(13, FontWeight.w500, p.muted),
      indicatorColor: p.text,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: Colors.transparent,
      overlayColor: WidgetStatePropertyAll(p.text.withValues(alpha: 0.04)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.muted,
      titleTextStyle: t(13.5, FontWeight.w500, p.text),
      subtitleTextStyle: t(12.5, FontWeight.w400, p.muted, h: 1.4),
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.brandSoft,
      elevation: 0,
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => t(11.5, s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500, s.contains(WidgetState.selected) ? p.brand : p.muted)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? p.brand : p.muted, size: 22)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      titleTextStyle: t(14, FontWeight.w600, p.text),
      barrierColor: const Color(0x80000000),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: p.shadow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(S.radius), side: BorderSide(color: p.border)),
      textStyle: t(13.5, FontWeight.w500, p.text),
    ),
    drawerTheme: DrawerThemeData(backgroundColor: p.sidebar, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      modalBarrierColor: const Color(0x80000000),
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.text,
      contentTextStyle: t(13.5, FontWeight.w500, p.surface),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(S.radiusSm)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.text, borderRadius: BorderRadius.circular(6)),
      textStyle: t(12, FontWeight.w500, p.surface),
      waitDuration: const Duration(milliseconds: 400),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.brand, linearTrackColor: p.neutralSoft, circularTrackColor: p.neutralSoft),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : p.faint),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.text : p.neutralSoft),
      trackOutlineColor: WidgetStatePropertyAll(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.text : p.surface),
      checkColor: WidgetStatePropertyAll(p.surface),
      side: BorderSide(color: p.borderStrong, width: 1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    sliderTheme: SliderThemeData(activeTrackColor: p.brand, inactiveTrackColor: p.neutralSoft, thumbColor: p.brand),
    datePickerTheme: DatePickerThemeData(backgroundColor: p.surface, surfaceTintColor: Colors.transparent),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}

/// Polaris primary button: near-black with a bevel (light top edge, dark
/// bottom edge) that presses in when tapped.
Widget polarisPrimaryBackground(BuildContext context, Set<WidgetState> states, Widget? child) {
  final pressed = states.contains(WidgetState.pressed);
  final hovered = states.contains(WidgetState.hovered);
  final disabled = states.contains(WidgetState.disabled);
  final colors = disabled
      ? const [Color(0xFF8A8A8A), Color(0xFF8A8A8A), Color(0xFF8A8A8A), Color(0xFF8A8A8A)]
      : pressed
          ? const [Color(0xFF111111), Color(0xFF1A1A1A), Color(0xFF1A1A1A), Color(0xFF2A2A2A)]
          : hovered
              ? const [Color(0xFF5C5C5C), Color(0xFF2A2A2A), Color(0xFF1F1F1F), Color(0xFF141414)]
              : const [Color(0xFF6B6B6B), Color(0xFF3A3A3A), Color(0xFF303030), Color(0xFF1F1F1F)];
  return DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(S.radiusSm),
      border: Border.all(color: const Color(0xFF0F0F0F)),
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: const [0, 0.08, 0.6, 1]),
      boxShadow: pressed || disabled ? null : const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 1), blurRadius: 1)],
    ),
    child: child,
  );
}

/// Polaris secondary button: white, hairline border, darker bottom edge.
Widget polarisSecondaryBackground(BuildContext context, Set<WidgetState> states, Widget? child) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final pressed = states.contains(WidgetState.pressed);
  final hovered = states.contains(WidgetState.hovered);
  final base = dark ? const Color(0xFF303030) : Colors.white;
  final bg = pressed ? (dark ? const Color(0xFF262626) : const Color(0xFFF1F1F1)) : hovered ? (dark ? const Color(0xFF383838) : const Color(0xFFFAFAFA)) : base;
  return DecoratedBox(
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(S.radiusSm),
      border: Border.all(color: dark ? const Color(0xFF4A4A4A) : const Color(0xFFE3E3E3)),
      boxShadow: pressed
          ? null
          : [BoxShadow(color: dark ? Colors.black : const Color(0xFFB5B5B5), offset: const Offset(0, 1), blurRadius: 0)],
    ),
    child: child,
  );
}

/// Light, dark or follow the system. Saved on the device.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';
  @override
  ThemeMode build() {
    final v = ref.read(sharedPrefsProvider).getString(_key);
    return ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.light);
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPrefsProvider).setString(_key, mode.name);
  }

  Future<void> toggle(Brightness current) => set(current == Brightness.dark ? ThemeMode.light : ThemeMode.dark);
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// Sidebar collapsed state on desktop. Saved on the device.
class SidebarCollapsedNotifier extends Notifier<bool> {
  static const _key = 'sidebar_collapsed';
  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(_key) ?? false;
  Future<void> toggle() async {
    state = !state;
    await ref.read(sharedPrefsProvider).setBool(_key, state);
  }
}

final sidebarCollapsedProvider = NotifierProvider<SidebarCollapsedNotifier, bool>(SidebarCollapsedNotifier.new);
