import 'package:flutter/material.dart';

/// One set of RUPP colors. Keep in step with the website's src/index.css.
class AppPalette {
  const AppPalette({
    required this.brand,
    required this.brandBright,
    required this.chrome,
    required this.primary,
    required this.primaryLight,
    required this.accent,
    required this.accentSoft,
    required this.gold,
    required this.background,
    required this.surface,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.danger,
    required this.dangerSoft,
    required this.warn,
    required this.warnSoft,
    required this.info,
    required this.plum,
    required this.toast,
    required this.sky,
  });

  final Color brand, brandBright, chrome, primary, primaryLight, accent, accentSoft, gold;
  final Color background, surface, text, textMuted, border;
  final Color danger, dangerSoft, warn, warnSoft, info, plum, toast, sky;

  /// The campus by day.
  static const day = AppPalette(
    brand: Color(0xFF1F4D3A),
    brandBright: Color(0xFF2B6A46),
    chrome: Color(0xFF1F4D3A),
    primary: Color(0xFF1F4D3A),
    primaryLight: Color(0xFFE4EFE7),
    accent: Color(0xFF2E7D32),
    accentSoft: Color(0xFFEBF4ED),
    gold: Color(0xFFD9A82B),
    background: Color(0xFFF4F3EE),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF17231C),
    textMuted: Color(0xFF5B655E),
    border: Color(0xFFE3E5DF),
    danger: Color(0xFFC62828),
    dangerSoft: Color(0xFFFDEEEE),
    warn: Color(0xFF6B3F04),
    warnSoft: Color(0xFFFDF0CC),
    info: Color(0xFF1565C0),
    plum: Color(0xFF6B21A8),
    toast: Color(0xFF17231C),
    sky: Color(0xFFDCECF7),
  );

  /// The campus at night.
  static const night = AppPalette(
    brand: Color(0xFF205A40),
    brandBright: Color(0xFF2A7253),
    chrome: Color(0xFF10201D),
    primary: Color(0xFF8FD3AB),
    primaryLight: Color(0xFF1D3B31),
    accent: Color(0xFF7FCF93),
    accentSoft: Color(0xFF1A372A),
    gold: Color(0xFFE8BB48),
    background: Color(0xFF0C1716),
    surface: Color(0xFF152523),
    text: Color(0xFFE8F0EB),
    textMuted: Color(0xFFA0B3AB),
    border: Color(0xFF294040),
    danger: Color(0xFFFF9B92),
    dangerSoft: Color(0xFF3D1F1E),
    warn: Color(0xFFF6D27C),
    warnSoft: Color(0xFF3A2F12),
    info: Color(0xFF92C5FF),
    plum: Color(0xFFD9B3FF),
    toast: Color(0xFF2A4A42),
    sky: Color(0xFF33507C),
  );
}

/// The colors of the current mode. They change with it, so they can't be used in `const` widgets.
///
/// Under white text use [brand] or [dangerSolid]. For text, icons and borders use [primary],
/// [accent] or [danger]. Cards and fields are [surface], never `Colors.white`.
class AppColors {
  static AppPalette _now = AppPalette.day;
  static bool get isDark => identical(_now, AppPalette.night);

  /// Only ThemeController calls this: the screens have to be rebuilt afterwards.
  static void use({required bool dark}) => _now = dark ? AppPalette.night : AppPalette.day;

  // The same in both modes
  static const primaryDark = Color(0xFF143326); // text on gold, map label
  static const dangerSolid = Color(0xFFC62828); // behind white text

  static Color get brand => _now.brand; // filled buttons and tickets, always under white text
  static Color get chrome => _now.chrome; // header of the home and store screens
  static Color get primary => _now.primary;
  static Color get primaryLight => _now.primaryLight; // mint surface
  static Color get accent => _now.accent; // fresh green (section titles, highlights)
  static Color get accentSoft => _now.accentSoft; // mint chip / icon background
  static Color get gold => _now.gold; // seal gold
  static Color get background => _now.background;
  static Color get surface => _now.surface;
  static Color get text => _now.text;
  static Color get textMuted => _now.textMuted;
  static Color get border => _now.border;
  static Color get success => _now.accent;
  static Color get danger => _now.danger;
  static Color get dangerSoft => _now.dangerSoft;
  static Color get warn => _now.warn;
  static Color get warnSoft => _now.warnSoft;
  static Color get info => _now.info;
  static Color get plum => _now.plum;
  static Color get toast => _now.toast;
  static Color get sky => _now.sky; // behind the 3D campus drawing

  /// Main call-to-action (Log in, Place order).
  static LinearGradient get ctaGradient => LinearGradient(colors: [_now.brandBright, _now.brand]);
}

class AppTheme {
  /// The Material theme for the current mode.
  static ThemeData get current {
    final dark = AppColors.isDark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppPalette.day.primary,
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: AppColors.primary,
      onPrimary: dark ? AppColors.background : Colors.white,
      secondary: AppColors.accent,
      tertiary: AppColors.gold,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textMuted,
      surfaceContainerLow: AppColors.surface,
      surfaceContainer: AppColors.surface,
      surfaceContainerHigh: AppColors.surface,
      surfaceContainerHighest: AppColors.primaryLight,
      outlineVariant: AppColors.border,
      error: AppColors.danger,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final text = base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text);
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color, width: width));

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      textTheme: text.copyWith(
        headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(color: AppColors.text, fontSize: 20, fontWeight: FontWeight.w700),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: field(AppColors.border),
        enabledBorder: field(AppColors.border),
        focusedBorder: field(AppColors.primary, 1.6),
        errorBorder: field(AppColors.danger),
        prefixIconColor: AppColors.textMuted,
        suffixIconColor: AppColors.textMuted,
        hintStyle: TextStyle(color: AppColors.textMuted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size.fromHeight(48),
          side: BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.brand : AppColors.surface),
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.text),
          iconColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.textMuted),
          side: WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        side: BorderSide(color: AppColors.border),
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.brand,
        secondarySelectedColor: AppColors.brand,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.text),
        ),
        checkmarkColor: Colors.white,
        secondaryLabelStyle: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primaryLight,
        elevation: 8,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.textMuted,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
              fontSize: 12,
              fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
              color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.textMuted,
            )),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.accent : null),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.accent),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.toast,
        contentTextStyle: const TextStyle(color: Colors.white),
      ),
      dividerTheme: DividerThemeData(color: AppColors.border, space: 1),
      // Smooth screen changes on Android: fade-forward slide (iOS keeps its default swipe).
      pageTransitionsTheme: PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(backgroundColor: AppColors.background),
      }),
    );
  }
}
