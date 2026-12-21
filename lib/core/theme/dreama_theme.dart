// Generated from dreama-contracts/tokens/dreama-tokens.json — Dreama Clinical Design System
import 'package:flutter/material.dart';

abstract final class DreamaColors {
  static const Color ink = Color(0xFF12233A);
  static const Color onInk = Color(0xFFFFFFFF);
  static const Color paper = Color(0xFFF6F7F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF0F2F5);
  static const Color onSurface = Color(0xFF12233A);
  static const Color duskIndigo = Color(0xFF3B3FBF);
  static const Color onDuskIndigo = Color(0xFFFFFFFF);
  static const Color duskIndigoHover = Color(0xFF2F32B4);
  static const Color duskIndigoTint = Color(0xFFF1EFFF);
  static const Color line = Color(0xFFD9DDE5);
  static const Color borderControl = Color(0xFF7B8597); // >= 3:1 WCAG 1.4.11
  static const Color mutedText = Color(0xFF5B6677);
  static const Color riskLow = Color(0xFF1F7A4D);
  static const Color onRiskLow = Color(0xFFFFFFFF);
  static const Color riskLowTint = Color(0xFFE8F5EE);
  static const Color riskModerate = Color(0xFFE0A800);
  static const Color onRiskModerate = Color(0xFF12233A);
  static const Color riskModerateTint = Color(0xFFFDF6DC);
  static const Color riskHigh = Color(0xFFC2410C);
  static const Color onRiskHigh = Color(0xFFFFFFFF);
  static const Color riskHighTint = Color(0xFFFCECE4);
  static const Color riskVeryHigh = Color(0xFF9F1239);
  static const Color onRiskVeryHigh = Color(0xFFFFFFFF);
  static const Color riskVeryHighTint = Color(0xFFF9E6EC);
  static const Color emergencyAlert = Color(0xFFB3261E);
  static const Color onEmergencyAlert = Color(0xFFFFFFFF);
  static const Color emergencyAlertTint = Color(0xFFFCEAE9);
}

abstract final class DreamaSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double s2xl = 24.0;
  static const double s3xl = 32.0;
  static const double s4xl = 48.0;
}

abstract final class DreamaRadius {
  static const double standard = 4.0;
  static const double sheet = 8.0;
}

abstract final class DreamaTheme {
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: DreamaColors.duskIndigo,
      onPrimary: DreamaColors.onDuskIndigo,
      surface: DreamaColors.surface,
      onSurface: DreamaColors.ink,
      error: DreamaColors.emergencyAlert,
      onError: DreamaColors.onEmergencyAlert,
      outline: DreamaColors.line,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: DreamaColors.paper,
      cardTheme: const CardThemeData(
        color: DreamaColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(DreamaRadius.standard)),
          side: BorderSide(color: DreamaColors.line, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: DreamaColors.paper,
        foregroundColor: DreamaColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: DreamaColors.duskIndigo,
          foregroundColor: DreamaColors.onDuskIndigo,
          minimumSize: const Size(double.infinity, 48),
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(DreamaRadius.standard)),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: DreamaColors.ink,
          backgroundColor: DreamaColors.surface,
          minimumSize: const Size(double.infinity, 48),
          side: const BorderSide(color: DreamaColors.borderControl, width: 1),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(DreamaRadius.standard)),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: DreamaColors.surface,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(DreamaRadius.standard)),
          borderSide: BorderSide(color: DreamaColors.borderControl, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(DreamaRadius.standard)),
          borderSide: BorderSide(color: DreamaColors.borderControl, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(DreamaRadius.standard)),
          borderSide: BorderSide(color: DreamaColors.duskIndigo, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(DreamaRadius.standard)),
          borderSide: BorderSide(color: DreamaColors.emergencyAlert, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(DreamaRadius.standard)),
          borderSide: BorderSide(color: DreamaColors.emergencyAlert, width: 2),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: DreamaColors.line,
        thickness: 1,
        space: 1,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DreamaRadius.standard),
        ),
        side: const BorderSide(color: DreamaColors.borderControl, width: 1.5),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: DreamaColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(DreamaRadius.sheet)),
          side: BorderSide(color: DreamaColors.line, width: 1),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: DreamaColors.ink,
        contentTextStyle: TextStyle(color: DreamaColors.onInk, fontSize: 14),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
