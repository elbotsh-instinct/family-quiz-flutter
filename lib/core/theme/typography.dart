import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Bundled families. Cairo carries the UI; Baloo Bhaijaan 2 is display-only.
abstract final class AppFonts {
  static const String body = 'Cairo';
  static const String display = 'Baloo';
}

/// Arabic type scale.
///
/// Arabic sits taller than Latin at the same point size (ascenders, dots below,
/// and diacritics), so every style gets a generous `height` — under 1.35 the
/// descenders of one line touch the next. Letter spacing stays at zero: Arabic
/// is connected script and spacing breaks the joins.
abstract final class AppTypography {
  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontFamily: AppFonts.display,
      fontSize: 40,
      height: 1.2,
      fontWeight: FontWeight.w700,
      color: AppColors.cream,
    ),
    displayMedium: TextStyle(
      fontFamily: AppFonts.display,
      fontSize: 30,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: AppColors.cream,
    ),
    headlineLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 26,
      height: 1.3,
      fontWeight: FontWeight.w800,
      color: AppColors.cream,
    ),
    headlineMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 22,
      height: 1.35,
      fontWeight: FontWeight.w800,
      color: AppColors.cream,
    ),
    titleLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 19,
      height: 1.4,
      fontWeight: FontWeight.w800,
      color: AppColors.cream,
    ),
    titleMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 16.5,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: AppColors.cream,
    ),
    bodyLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 16,
      height: 1.55,
      fontWeight: FontWeight.w400,
      color: AppColors.creamDim,
    ),
    bodyMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 14.5,
      height: 1.55,
      fontWeight: FontWeight.w400,
      color: AppColors.creamDim,
    ),
    bodySmall: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 13,
      height: 1.5,
      fontWeight: FontWeight.w400,
      color: AppColors.creamMuted,
    ),
    labelLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 15,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: AppColors.cream,
    ),
    labelMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 13,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: AppColors.creamDim,
    ),
    labelSmall: TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 11.5,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: AppColors.creamMuted,
    ),
  );

  /// A display style for one-off headings (app title, mode hero).
  static TextStyle display({double size = 34, Color color = AppColors.cream}) {
    return TextStyle(
      fontFamily: AppFonts.display,
      fontSize: size,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: color,
    );
  }

  /// Small caps-ish label used above sections ("اختر الطور").
  static const TextStyle overline = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 12,
    height: 1.4,
    fontWeight: FontWeight.w600,
    color: AppColors.creamMuted,
  );
}
