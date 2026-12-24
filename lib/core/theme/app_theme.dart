import 'package:flutter/material.dart';

/// Design tokens and Material theme aligned with the Safar Driver dark lime UI (#000000 + #A8F002).
class AppTheme {
  AppTheme._();

  // Brand & structural tokens
  static const Color accentLime = Color(0xFFA8F002);
  static const Color onAccent = Colors.black;
  static const Color primaryTeal = accentLime;
  static const Color heroDarkTeal = Color(0xFF0A0A0C);
  static const Color heroTealAccent = Color(0xFF1E1E22);
  static const Color accentAmber = Color(0xFFF59E0B);
  static const Color canvasBg = Colors.black;
  static const Color surfaceWhite = Color(0xFF141416);
  static const Color elevatedSurface = Color(0xFF1E1E22);
  static const Color mintSurface = Color(0xFF1A2906);
  static const Color mintBorder = Color(0xFF3E5C0A);
  static const Color borderSlate = Color(0xFF2C2C32);

  // Typography tokens
  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xFFD4D4D8);
  static const Color textMuted = Color(0xFFA1A1AA);
  static const Color textSubtle = Color(0xFF71717A);

  // Semantic status tokens (calibrated for dark #000000 / #141416 surfaces)
  static const Color successBg = Color(0xFF1A2B08);
  static const Color successFg = accentLime;
  static const Color infoBg = Color(0xFF112238);
  static const Color infoFg = Color(0xFF60A5FA);
  static const Color warningBg = Color(0xFF2A1D06);
  static const Color warningFg = Color(0xFFFBBF24);
  static const Color dangerBg = Color(0xFF311014);
  static const Color dangerFg = Color(0xFFF87171);
  static const Color dangerSolid = Color(0xFFDC2626);
  static const Color dangerBorder = Color(0xFF7F1D1D);
  static const Color warningBorder = Color(0xFF78350F);

  /// Bundled fonts, so that Amharic and symbols show without internet access.
  static const String fontFamily = 'Roboto';
  static const List<String> fontFamilyFallback = <String>['NotoSansEthiopic', 'SafarSymbols'];

  static ThemeData get light => ThemeData(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: accentLime,
          onPrimary: onAccent,
          secondary: accentAmber,
          onSecondary: Colors.black,
          surface: surfaceWhite,
          onSurface: textPrimary,
          error: dangerFg,
          onError: Colors.black,
        ),
        scaffoldBackgroundColor: canvasBg,
        canvasColor: elevatedSurface,
        appBarTheme: const AppBarTheme(
          backgroundColor: canvasBg,
          foregroundColor: textPrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
        cardTheme: CardThemeData(
          color: surfaceWhite,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: borderSlate),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: surfaceWhite,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
          contentTextStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textSecondary,
            fontSize: 14,
            height: 1.45,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: borderSlate),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: surfaceWhite,
          modalBackgroundColor: surfaceWhite,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: elevatedSurface,
          contentTextStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textPrimary,
            fontWeight: FontWeight.w600,
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: borderSlate),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: surfaceWhite,
          selectedColor: accentLime,
          secondarySelectedColor: accentLime,
          disabledColor: elevatedSurface,
          side: const BorderSide(color: borderSlate),
          checkmarkColor: onAccent,
          labelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
          secondaryLabelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: onAccent,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: elevatedSurface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          hintStyle: const TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, color: textSubtle, fontSize: 14),
          labelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textMuted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: borderSlate),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: borderSlate),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: accentLime, width: 1.6),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: dangerFg),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            backgroundColor: accentLime,
            foregroundColor: onAccent,
            elevation: 0,
            textStyle: const TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 15, fontWeight: FontWeight.w800),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
            foregroundColor: textPrimary,
            backgroundColor: surfaceWhite,
            side: const BorderSide(color: borderSlate),
            textStyle: const TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 14, fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: accentLime,
            textStyle: const TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontWeight: FontWeight.w700),
          ),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: accentLime,
          linearTrackColor: borderSlate,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: heroDarkTeal,
          surfaceTintColor: Colors.transparent,
          indicatorColor: accentLime,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              color: selected ? accentLime : textMuted,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? onAccent : textMuted,
              size: 22,
            );
          }),
        ),
        dividerTheme: const DividerThemeData(
          color: borderSlate,
          thickness: 1,
          space: 1,
        ),
      );
}
