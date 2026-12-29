import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// All colors used in the app — change them here only.
class AppColors {
  static const primary = Color(0xFF0B6E8A);
  static const primaryDark = Color(0xFF08546A);
  static const primarySoft = Color(0xFFE3F1F5);
  static const background = Color(0xFFE8F1F4);
  static const surface = Colors.white;
  static const ink = Color(0xFF0F1E2B);
  static const muted = Color(0xFF4A5866); // darker than before for easier reading
  static const border = Color(0xFFE1E8ED);
  static const inputBorder = Color(0xFFCBD5DD);
  static const track = Color(0xFFE3E9ED);
  static const danger = Color(0xFFB42318);
  static const success = Color(0xFF1F7A4D);

  // Fundus illustration colors
  static const fundus = Color(0xFFE79A6E);
  static const fundusRing = Color(0xFFF3D3BE);
}

/// Each part of the patient's file has its own color, on its icon only, so it's
/// quick to recognize. Red, orange and bright green stay for results.
class SectionStyle {
  final Color ink;
  final Color soft;
  const SectionStyle(this.ink, this.soft);

  static const sugar = SectionStyle(Color(0xFF1D5FA8), Color(0xFFDFEBF9));
  static const pressure = SectionStyle(Color(0xFF8B3A78), Color(0xFFF5E3F0));
  static const a1c = SectionStyle(Color(0xFF5546A8), Color(0xFFE8E5F8));
  static const medicine = SectionStyle(Color(0xFF1F6B4A), Color(0xFFDDF0E6));
  static const eye = SectionStyle(AppColors.primary, Color(0xFFDCEFF4));
}

/// All text sizes in one place. Many users have weak eyesight (diabetic
/// retinopathy, older age), so nothing in the app is smaller than [caption].
/// Change a size here and it changes everywhere.
class AppText {
  static const double caption = 13; // tiny notes, disclaimers, badges
  static const double small = 14; // dates, hints, secondary lines
  static const double body = 16; // normal text
  static const double bodyLarge = 17; // emphasized text, buttons
  static const double subtitle = 18; // card titles, section headers
  static const double title = 22; // screen titles
  static const double headline = 24; // big results
  static const double display = 28; // welcome title, codes
}

class AppTheme {
  static ThemeData light(Locale locale) {
    // Inter for English, Cairo for Arabic
    final base = locale.languageCode == 'ar'
        ? GoogleFonts.cairoTextTheme()
        : GoogleFonts.interTextTheme();
    // Bigger defaults (used by Text without a style, buttons and inputs)
    final textTheme = base.copyWith(
      bodySmall: base.bodySmall?.copyWith(fontSize: AppText.small),
      bodyMedium: base.bodyMedium?.copyWith(fontSize: AppText.body),
      bodyLarge: base.bodyLarge?.copyWith(fontSize: AppText.bodyLarge),
      labelLarge: base.labelLarge?.copyWith(fontSize: AppText.body),
      labelMedium: base.labelMedium?.copyWith(fontSize: AppText.small),
      labelSmall: base.labelSmall?.copyWith(fontSize: AppText.caption),
      titleSmall: base.titleSmall?.copyWith(fontSize: AppText.body),
      titleMedium: base.titleMedium?.copyWith(fontSize: AppText.bodyLarge),
      titleLarge: base.titleLarge?.copyWith(fontSize: AppText.title),
    );

    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        surface: AppColors.surface,
      ),
      textTheme: textTheme.apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: shape,
          elevation: 0,
          textStyle: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          backgroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: shape,
          side: const BorderSide(color: AppColors.inputBorder),
          textStyle: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
    );
  }

  /// White box with a soft shadow — used for cards across the app.
  static BoxDecoration card({double radius = 22}) => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(color: Color(0x1A083E50), blurRadius: 18, offset: Offset(0, 6)),
        ],
      );

  /// The same look for cards that are a [Material] (the ones you can tap).
  static const double elevation = 4;
  static const shadow = Color(0x66083E50);
}
