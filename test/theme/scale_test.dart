import 'package:family_quiz/core/theme/tokens.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Phase 2 grid, held to itself.
///
/// The audit found ten text sizes on one screen and twelve on another. The cause
/// was not a missing style, it was that no number was ever disallowed. This test
/// is the "disallowed": the ladder is the brief's, every rung is on it, and the
/// old names still carry the values the screens were drawn with.
void main() {
  test('the spacing ladder is the one the brief names', () {
    expect(<double>[
      AppSpacing.s4,
      AppSpacing.s8,
      AppSpacing.s12,
      AppSpacing.s16,
      AppSpacing.s20,
      AppSpacing.s24,
      AppSpacing.s32,
      AppSpacing.s40,
      AppSpacing.s48,
    ], <double>[4, 8, 12, 16, 20, 24, 32, 40, 48]);
  });

  test('the old spacing names still carry their old values', () {
    expect(AppSpacing.xs, AppSpacing.s4);
    expect(AppSpacing.sm, AppSpacing.s8);
    expect(AppSpacing.md, AppSpacing.s12);
    expect(AppSpacing.lg, AppSpacing.s16);
    expect(AppSpacing.xl, AppSpacing.s24);
    expect(AppSpacing.xxl, AppSpacing.s32);
    expect(AppSpacing.xxxl, AppSpacing.s48);
    // The two deliberate exceptions, named so they cannot spread by accident.
    expect(AppSpacing.xxs, 2);
    expect(AppSpacing.jumbo, 64);
    // The gutter is the 20 rung under another name.
    expect(AppSpacing.gutter, AppSpacing.s20);
  });

  test('every radius rung is a multiple of four', () {
    for (final double rung in <double>[
      AppRadius.r8,
      AppRadius.r12,
      AppRadius.r16,
      AppRadius.r24,
      AppRadius.r32,
    ]) {
      expect(rung % 4, 0, reason: '$rung is off the grid');
    }
  });

  test('the type ladder only goes up, and every size has a height', () {
    const List<double> ladder = AppType.ladder;
    expect(AppType.button, AppType.body, reason: 'a button is body size, not a seventh number');
    for (int i = 1; i < ladder.length; i++) {
      expect(ladder[i], greaterThan(ladder[i - 1]), reason: 'the ladder is out of order');
    }
    for (final double size in ladder) {
      expect(AppType.heightOf(size), greaterThanOrEqualTo(1.2), reason: 'Arabic needs the room');
    }
  });

  test('the type ladder is on the same grid as the spacing', () {
    for (final double size in AppType.ladder) {
      expect(size % 4, 0, reason: '$size is not a rung');
    }
  });
}
