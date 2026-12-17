import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Bundled families. Cairo carries the UI; Baloo Bhaijaan 2 is display-only.
abstract final class AppFonts {
  static const String body = 'Cairo';
  static const String display = 'Baloo';

  /// Answers only for characters the two families above do not carry: the ﷺ
  /// ligature (U+FDFA), which appears 78 times in the bank and draws as an
  /// empty box without it. Never a primary family.
  static const List<String> fallback = <String>['NotoNaskhArabic'];
}

/// Explicit sizes for dense UI — board tiles, counters, badges — where a full
abstract final class AppTypeSize {
  static const double micro = 10;
  static const double microPlus = 10.5;
  static const double tiny = 11;
  static const double tinyPlus = 11.5;
  static const double small = 13;
  static const double reading = 17;
  static const double button = 18;
  static const double points = 22;
  static const double questionLarge = 24;

  /// A one-line statement read across a table by two people at once.
  static const double statement = 30;

  /// The 3-2-1 of a buzzer round: the biggest thing on the screen, read at arm's
  /// length across a table.
  static const double countdown = 120;

  /// The seconds left to answer: smaller than the countdown, bigger than the
  /// question, because it is the second thing a table watches.
  static const double clock = 64;

  /// A final score on a scoreboard tile: the number a table reads from the far
  /// side, so it takes the height the tile gives it.
  static const double scoreBoard = 200;
}

/// Arabic type scale.
///
/// Arabic sits taller than Latin at the same point size (ascenders, dots below,
/// and diacritics), so every style gets a generous `height` — under 1.35 the
/// descenders of one line touch the next. Letter spacing stays at zero: Arabic
/// is connected script and spacing breaks the joins.
abstract final class AppTypography {
  /// A grid tile's label: a table cell, one step below labelSmall, because
  /// twenty-one tiles share one screen and the label has to stay legible.
  static const double tileLabelSize = 10.5;

  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontFamily: AppFonts.display,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 40,
      height: 1.2,
      fontWeight: FontWeight.w700,
      color: AppColors.cream,
    ),
    displayMedium: TextStyle(
      fontFamily: AppFonts.display,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 30,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: AppColors.cream,
    ),
    headlineLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 26,
      height: 1.3,
      fontWeight: FontWeight.w800,
      color: AppColors.cream,
    ),
    headlineMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 22,
      height: 1.35,
      fontWeight: FontWeight.w800,
      color: AppColors.cream,
    ),
    titleLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 19,
      height: 1.4,
      fontWeight: FontWeight.w800,
      color: AppColors.cream,
    ),
    titleMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 16.5,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: AppColors.cream,
    ),
    bodyLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 16,
      height: 1.55,
      fontWeight: FontWeight.w400,
      color: AppColors.creamDim,
    ),
    bodyMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 14.5,
      height: 1.55,
      fontWeight: FontWeight.w400,
      color: AppColors.creamDim,
    ),
    bodySmall: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 13,
      height: 1.5,
      fontWeight: FontWeight.w400,
      color: AppColors.creamMuted,
    ),
    labelLarge: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 15,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: AppColors.cream,
    ),
    labelMedium: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      fontSize: 13,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: AppColors.creamDim,
    ),
    labelSmall: TextStyle(
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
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
      fontFamilyFallback: AppFonts.fallback,
      fontSize: size,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: color,
    );
  }

  /// Small caps-ish label used above sections ("اختر الطور").
  static const TextStyle overline = TextStyle(
    fontFamily: AppFonts.body,
    fontFamilyFallback: AppFonts.fallback,
    fontSize: 12,
    height: 1.4,
    fontWeight: FontWeight.w600,
    color: AppColors.creamMuted,
  );
}
