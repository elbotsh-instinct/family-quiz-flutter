import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Assembles the single app theme from the tokens.
abstract final class AppTheme {
  static const ColorScheme _scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.brass,
    onPrimary: AppColors.onBrass,
    primaryContainer: AppColors.brassDeep,
    onPrimaryContainer: AppColors.brassSoft,
    secondary: AppColors.teal,
    onSecondary: AppColors.cream,
    secondaryContainer: AppColors.tealDeep,
    onSecondaryContainer: AppColors.creamDim,
    tertiary: AppColors.clay,
    onTertiary: AppColors.cream,
    error: AppColors.danger,
    onError: AppColors.cream,
    surface: AppColors.surface,
    onSurface: AppColors.cream,
    surfaceContainerHighest: AppColors.surfaceRaised,
    onSurfaceVariant: AppColors.creamMuted,
    outline: AppColors.hairlineStrong,
    outlineVariant: AppColors.hairline,
    shadow: AppColors.shadow,
    scrim: AppColors.scrim,
    inverseSurface: AppColors.cream,
    onInverseSurface: AppColors.ink,
  );

  static ThemeData dark() {
    final ThemeData base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: _scheme,
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.fallback,
      scaffoldBackgroundColor: AppColors.ink,
      canvasColor: AppColors.ink,
      splashColor: AppColors.brassWash,
      highlightColor: AppColors.transparent,
      hoverColor: AppColors.creamWash,
      visualDensity: VisualDensity.standard,
      textTheme: AppTypography.textTheme,
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.transparent,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: AppColors.cream,
        titleTextStyle: AppTypography.textTheme.titleMedium,
        iconTheme: const IconThemeData(color: AppColors.creamDim, size: 22),
      ),
      iconTheme: const IconThemeData(color: AppColors.creamDim, size: 22),
      dividerTheme: const DividerThemeData(color: AppColors.hairline, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.hairline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.brass,
          foregroundColor: AppColors.onBrass,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          textStyle: AppTypography.textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.brassSoft,
          textStyle: AppTypography.textTheme.labelLarge,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: AppTypography.textTheme.bodyMedium,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.brass),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: AppTypography.textTheme.bodySmall,
      ),
    );
  }
}
