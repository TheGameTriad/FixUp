import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ── Theme-aware color helper ──────────────────────────────────────────────────
// Usage: context.colors.background, context.colors.surface, etc.
// Automatically returns DarkColors values in dark mode and AppColors in light.

extension AppTheme on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  // Backgrounds
  Color get bgColor      => isDark ? DarkColors.bg      : AppColors.background;
  Color get surfColor    => isDark ? DarkColors.surface  : AppColors.surface;
  Color get surf2Color   => isDark ? DarkColors.surface2 : AppColors.surfaceVariant;

  // Text
  Color get textPrimary    => isDark ? DarkColors.white    : AppColors.textPrimary;
  Color get textSecondary  => isDark ? DarkColors.textSub  : AppColors.textSecondary;
  Color get textTertiary   => isDark ? DarkColors.textMuted: AppColors.textTertiary;

  // Borders
  Color get borderColor  => isDark ? DarkColors.border      : AppColors.border;

  // Brand
  Color get primaryColor => isDark ? DarkColors.orange       : AppColors.primary;
  Color get primaryContainer => isDark ? DarkColors.orangeContainer : AppColors.primaryContainer;
  Color get primaryBorder    => isDark ? DarkColors.orangeBorder    : AppColors.primaryBorder;

  // Semantic
  Color get successColor     => isDark ? DarkColors.success          : AppColors.success;
  Color get successContainer => isDark ? DarkColors.successContainer : AppColors.successContainer;
  Color get warningColor     => isDark ? DarkColors.warning          : AppColors.warning;
  Color get warningContainer => isDark ? DarkColors.warningContainer : AppColors.warningContainer;
  Color get errorColor       => isDark ? DarkColors.error            : AppColors.error;
  Color get errorContainer   => isDark ? DarkColors.errorContainer   : AppColors.errorContainer;

  // Shadows (neumorphic shadows don't make sense in dark — use subtle single shadow)
  List<BoxShadow> get cardShadow => isDark
      ? [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 12, offset: const Offset(0, 4))]
      : AppShadows.card;
  List<BoxShadow> get cardSmShadow => isDark
      ? [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 6, offset: const Offset(0, 2))]
      : AppShadows.cardSm;
  List<BoxShadow> get buttonShadow => isDark
      ? [BoxShadow(color: DarkColors.orange.withValues(alpha: 0.15), blurRadius: 12, offset: const Offset(0, 4))]
      : AppShadows.button;
  List<BoxShadow> get sheetShadow => isDark
      ? [BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 24, offset: const Offset(0, -4))]
      : AppShadows.bottomSheet;
}

// ── Design Tokens ────────────────────────────────────────────────────────────

class AppColors {
  AppColors._();

  // Brand
  static const primary = Color(0xFF2563EB);
  static const primaryLight = Color(0xFF3B82F6);
  static const primaryDark = Color(0xFF1D4ED8);
  static const primaryContainer = Color(0xFFEFF6FF);
  static const primaryBorder = Color(0xFFBFDBFE);

  static const secondary = Color(0xFFFACC15);
  static const secondaryDark = Color(0xFFF59E0B);
  static const secondaryContainer = Color(0xFFFEF9C3);

  // Surfaces
  static const background = Color(0xFFF1F5F9);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceVariant = Color(0xFFF8FAFC);

  // Text
  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF475569);
  static const textTertiary = Color(0xFF94A3B8);
  static const textInverse = Color(0xFFFFFFFF);

  // Borders
  static const border = Color(0xFFE2E8F0);
  static const borderFocus = Color(0xFF93C5FD);

  // Semantic
  static const success = Color(0xFF10B981);
  static const successContainer = Color(0xFFD1FAE5);
  static const successText = Color(0xFF065F46);

  static const warning = Color(0xFFF59E0B);
  static const warningContainer = Color(0xFFFEF3C7);
  static const warningText = Color(0xFF92400E);

  static const error = Color(0xFFEF4444);
  static const errorContainer = Color(0xFFFEE2E2);
  static const errorText = Color(0xFF991B1B);
}

class AppShadows {
  AppShadows._();

  // Neumorphic raised card (bg surface, dual shadow)
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0xFFC2CDD9), blurRadius: 14, offset: Offset(6, 6)),
    BoxShadow(color: Color(0xFFFFFFFF), blurRadius: 14, offset: Offset(-6, -6)),
  ];

  // Larger card / panel
  static const List<BoxShadow> cardLg = [
    BoxShadow(color: Color(0xFFB5C2D0), blurRadius: 22, offset: Offset(10, 10)),
    BoxShadow(color: Color(0xFFFFFFFF), blurRadius: 22, offset: Offset(-10, -10)),
  ];

  // Blue-tinted raised (logo, primary feature)
  static const List<BoxShadow> cardBlue = [
    BoxShadow(color: Color(0x402563EB), blurRadius: 18, offset: Offset(0, 7)),
    BoxShadow(color: Color(0xFFB5C2D0), blurRadius: 8, offset: Offset(5, 5)),
    BoxShadow(color: Color(0xFFFFFFFF), blurRadius: 8, offset: Offset(-5, -5)),
  ];

  // Small raised (chips, icon buttons)
  static const List<BoxShadow> cardSm = [
    BoxShadow(color: Color(0xFFC2CDD9), blurRadius: 8, offset: Offset(3, 3)),
    BoxShadow(color: Color(0xFFFFFFFF), blurRadius: 8, offset: Offset(-3, -3)),
  ];

  // Primary button neumorphic elevation
  static const List<BoxShadow> button = [
    BoxShadow(color: Color(0x4A2563EB), blurRadius: 18, offset: Offset(0, 7)),
    BoxShadow(color: Color(0xFFB5C2D0), blurRadius: 8, offset: Offset(5, 5)),
    BoxShadow(color: Color(0xFFFFFFFF), blurRadius: 8, offset: Offset(-5, -5)),
  ];

  // Bottom sheet top shadow
  static const List<BoxShadow> bottomSheet = [
    BoxShadow(color: Color(0xFFC2CDD9), blurRadius: 24, offset: Offset(0, -6)),
    BoxShadow(color: Color(0xFFFFFFFF), blurRadius: 12, offset: Offset(0, -2)),
  ];
}

// ── Light Theme ───────────────────────────────────────────────────────────────

ThemeData lightTheme() {
  const primary = AppColors.primary;
  const secondary = AppColors.secondary;
  const onSurface = AppColors.textPrimary;

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      secondary: secondary,
      onSurface: onSurface,
      surface: AppColors.surface,
      brightness: Brightness.light,
    ),
  );

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    textTheme: GoogleFonts.poppinsTextTheme(base.textTheme).copyWith(
      displayLarge: GoogleFonts.poppins(
        fontSize: 57,
        fontWeight: FontWeight.w800,
        color: onSurface,
        letterSpacing: -0.5,
      ),
      headlineLarge: GoogleFonts.poppins(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: onSurface,
        letterSpacing: -0.5,
      ),
      headlineMedium: GoogleFonts.poppins(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: onSurface,
        letterSpacing: -0.3,
      ),
      headlineSmall: GoogleFonts.poppins(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: onSurface,
        letterSpacing: -0.3,
      ),
      titleLarge: GoogleFonts.poppins(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: onSurface,
        letterSpacing: -0.2,
      ),
      titleMedium: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: onSurface,
        letterSpacing: 0,
      ),
      titleSmall: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: onSurface,
        letterSpacing: 0,
      ),
      bodyLarge: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: onSurface,
        height: 1.5,
      ),
      bodyMedium: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
        height: 1.5,
      ),
      bodySmall: GoogleFonts.poppins(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: AppColors.textTertiary,
        height: 1.4,
      ),
      labelLarge: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: onSurface,
        letterSpacing: 0.1,
      ),
      labelMedium: GoogleFonts.poppins(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
        letterSpacing: 0.1,
      ),
      labelSmall: GoogleFonts.poppins(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: onSurface,
      titleTextStyle: GoogleFonts.poppins(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
      shadowColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: AppColors.background,
      elevation: 0,
      shadowColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.background,
      indicatorColor: AppColors.primaryContainer,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? primary : AppColors.textTertiary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? primary : AppColors.textTertiary,
          size: 22,
        );
      }),
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      overlayColor: WidgetStateProperty.all(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.textPrimary,
      contentTextStyle: GoogleFonts.poppins(
        color: Colors.white,
        fontWeight: FontWeight.w500,
        fontSize: 13,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 8,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: primary,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 8,
      shadowColor: const Color(0x18000000),
      titleTextStyle: GoogleFonts.poppins(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.border, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        textStyle: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: AppColors.textSecondary,
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFE6ECF2),
      labelStyle: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
      ),
      hintStyle: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.textTertiary,
      ),
      prefixIconColor: AppColors.textTertiary,
      suffixIconColor: AppColors.textTertiary,
      // Neumorphic inset: dark top/left border, light bottom/right border
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFC2CDD9), width: 1.0),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFC2CDD9), width: 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.background,
      labelStyle: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.textPrimary,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      selectedColor: AppColors.primaryContainer,
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 0.8,
      space: 0,
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
  );
}

// ── Dark Palette ──────────────────────────────────────────────────────────────

class DarkColors {
  DarkColors._();

  // Base palette — sidebar navy as the universal background
  static const bg         = Color(0xFF12141F);      // page background (sidebar colour)
  static const surface    = Color(0xFF1A1D2E);      // cards / drawer
  static const surface2   = Color(0xFF222540);      // elevated panels / icon boxes
  static const orange     = Color(0xFFFF6B1A);      // primary accent
  static const orangeGlow = Color(0x33FF6B1A);      // 20% glow
  static const orangeContainer = Color(0x1AFF6B1A); // 10% tint
  static const orangeBorder    = Color(0x40FF6B1A); // 25% border
  static const white      = Color(0xFFFFFFFF);
  static const textSub    = Color(0xFFB0B3C6);
  static const textMuted  = Color(0xFF6B6F8E);
  static const border     = Color(0xFF2E3155);      // slightly lighter border
  static const inputFill  = Color(0xFF1A1D2E);
  static const success    = Color(0xFF10B981);
  static const successContainer = Color(0x1A10B981);
  static const warning    = Color(0xFFF59E0B);
  static const warningContainer = Color(0x1AF59E0B);
  static const error      = Color(0xFFEF4444);
  static const errorContainer   = Color(0x1AEF4444);
}

// ── Dark Theme ────────────────────────────────────────────────────────────────

ThemeData darkTheme() {
  const primary   = DarkColors.orange;
  const onPrimary = DarkColors.white;
  const bg        = DarkColors.bg;
  const surf      = DarkColors.surface;
  const onSurf    = DarkColors.white;

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary:          primary,
      onPrimary:        onPrimary,
      primaryContainer: DarkColors.orangeContainer,
      onPrimaryContainer: DarkColors.orange,
      secondary:        DarkColors.orange,
      onSecondary:      DarkColors.white,
      surface:          surf,
      onSurface:        onSurf,
      surfaceContainerHighest: DarkColors.surface2,
      outline:          DarkColors.border,
      error:            DarkColors.error,
      onError:          DarkColors.white,
    ),
  );

  return base.copyWith(
    scaffoldBackgroundColor: bg,
    textTheme: GoogleFonts.poppinsTextTheme(base.textTheme).copyWith(
      displayLarge:  GoogleFonts.poppins(fontSize: 57, fontWeight: FontWeight.w800, color: onSurf, letterSpacing: -0.5),
      headlineLarge: GoogleFonts.poppins(fontSize: 32, fontWeight: FontWeight.w700, color: onSurf, letterSpacing: -0.5),
      headlineMedium:GoogleFonts.poppins(fontSize: 28, fontWeight: FontWeight.w700, color: onSurf, letterSpacing: -0.3),
      headlineSmall: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w700, color: onSurf, letterSpacing: -0.3),
      titleLarge:    GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w700, color: onSurf, letterSpacing: -0.2),
      titleMedium:   GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: onSurf),
      titleSmall:    GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: onSurf),
      bodyLarge:     GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w400, color: onSurf, height: 1.5),
      bodyMedium:    GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w400, color: DarkColors.textSub, height: 1.5),
      bodySmall:     GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w400, color: DarkColors.textMuted, height: 1.4),
      labelLarge:    GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: onSurf, letterSpacing: 0.1),
      labelMedium:   GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: DarkColors.textSub, letterSpacing: 0.1),
      labelSmall:    GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.5),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS:     CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS:   CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux:   FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: onSurf,
      shadowColor: Colors.transparent,
      titleTextStyle: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700, color: onSurf),
    ),
    cardTheme: CardThemeData(
      color: surf,
      elevation: 0,
      shadowColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: DarkColors.border, width: 0.8),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bg,
      indicatorColor: DarkColors.orangeContainer,
      indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? primary : DarkColors.textMuted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(color: selected ? primary : DarkColors.textMuted, size: 22);
      }),
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      overlayColor: WidgetStateProperty.all(Colors.transparent),
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: DarkColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: DarkColors.surface2,
      contentTextStyle: GoogleFonts.poppins(color: onSurf, fontWeight: FontWeight.w500, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 8,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: primary),
    dialogTheme: DialogThemeData(
      backgroundColor: surf,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 8,
      titleTextStyle: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700, color: onSurf),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: onSurf,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.1),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: onSurf,
        side: const BorderSide(color: DarkColors.border, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        textStyle: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.1),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: DarkColors.textSub,
        backgroundColor: DarkColors.surface2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: DarkColors.inputFill,
      labelStyle: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w500, color: DarkColors.textSub),
      hintStyle: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w400, color: DarkColors.textMuted),
      prefixIconColor: DarkColors.textMuted,
      suffixIconColor: DarkColors.textMuted,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: DarkColors.border, width: 1.0)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: DarkColors.border, width: 1.0)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: primary, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: DarkColors.error, width: 1)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: DarkColors.error, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: DarkColors.surface2,
      labelStyle: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500, color: onSurf),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: const BorderSide(color: DarkColors.border, width: 0.8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      selectedColor: DarkColors.orangeContainer,
    ),
    dividerTheme: const DividerThemeData(
      color: DarkColors.border,
      thickness: 0.8,
      space: 0,
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      textColor: DarkColors.white,
      iconColor: DarkColors.textSub,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? DarkColors.orange : DarkColors.textMuted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? DarkColors.orangeContainer : DarkColors.border),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: DarkColors.surface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: DarkColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
  );
}
