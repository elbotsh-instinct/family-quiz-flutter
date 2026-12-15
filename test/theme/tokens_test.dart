import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _luminance(Color color) {
  double channel(double value) {
    return value <= 0.03928
        ? value / 12.92
        : ((value + 0.055) / 1.055) * ((value + 0.055) / 1.055) * 1.0;
  }

  final double r = channel(color.r);
  final double g = channel(color.g);
  final double b = channel(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double contrast(Color a, Color b) {
  final double la = _luminance(a);
  final double lb = _luminance(b);
  final double lighter = la > lb ? la : lb;
  final double darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('contrast on the warm dark room', () {
    test('body text clears AA on every surface', () {
      for (final Color surface in <Color>[
        AppColors.ink,
        AppColors.surface,
        AppColors.surfaceRaised,
      ]) {
        expect(contrast(AppColors.cream, surface), greaterThan(7));
        expect(contrast(AppColors.creamDim, surface), greaterThan(4.5));
      }
    });

    test('muted text is still legible on the card surface', () {
      expect(contrast(AppColors.creamMuted, AppColors.surface), greaterThan(4.5));
    });

    test('brass reads as an accent, not as text', () {
      expect(contrast(AppColors.brass, AppColors.ink), greaterThan(4.5));
      expect(contrast(AppColors.brass, AppColors.surface), greaterThan(4));
    });
  });

  group('scales', () {
    test('spacing steps increase', () {
      const List<double> steps = <double>[
        AppSpacing.xxs,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xxl,
        AppSpacing.xxxl,
      ];
      for (int i = 1; i < steps.length; i++) {
        expect(steps[i], greaterThan(steps[i - 1]));
      }
    });

    test('Arabic type keeps room for descenders', () {
      const TextTheme theme = AppTypography.textTheme;
      for (final TextStyle? style in <TextStyle?>[
        theme.bodyLarge,
        theme.bodyMedium,
        theme.titleLarge,
        theme.headlineMedium,
      ]) {
        expect(style?.height, greaterThanOrEqualTo(1.3));
        expect(style?.fontFamily, AppFonts.body);
      }
      expect(AppTypography.textTheme.displayLarge?.fontFamily, AppFonts.display);
    });
  });

  group('theme assembly', () {
    test('theme is dark, warm and built from tokens', () {
      final ThemeData theme = AppTheme.dark();
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, AppColors.ink);
      expect(theme.colorScheme.primary, AppColors.brass);
      expect(theme.colorScheme.surface, AppColors.surface);
      expect(theme.textTheme.bodyMedium?.fontFamily, AppFonts.body);
      expect(theme.useMaterial3, isTrue);
    });
  });
}
