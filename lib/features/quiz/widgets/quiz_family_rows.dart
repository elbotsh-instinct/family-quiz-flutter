import 'dart:async';
import 'dart:math' as math;

import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One family row: its name, how many of it are on tonight, and its cards.
class QuizFamilyRow extends StatelessWidget {
  const QuizFamilyRow({
    super.key,
    required this.label,
    required this.categories,
    required this.isSelected,
    required this.isPlayable,
    required this.onToggle,
    this.muted = const <String>{},
    this.keyOf,
  });

  final String label;
  final List<String> categories;
  final bool Function(String name) isSelected;
  final bool Function(String name) isPlayable;
  final void Function(String name) onToggle;

  /// Names whose selection is being drawn elsewhere for a moment (the view
  /// switch flight), so the card paints unselected until the flight lands.
  final Set<String> muted;

  /// Lets the screen address one card's rect for that flight.
  final GlobalKey Function(String name)? keyOf;

  @override
  Widget build(BuildContext context) {
    final int picked = categories.where(isSelected).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 2, end: 2, bottom: AppSpacing.xs),
          child: Row(
            children: <Widget>[
              Text(label, style: AppTypography.textTheme.titleMedium),
              const SizedBox(width: AppSpacing.xs),
              // The count counts up rather than snapping: a family picking its
              // fourth category should see the number move.
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: picked.toDouble()),
                // Reduce-motion: the number is still right, it just does not
                // travel to get there.
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base,
                curve: AppMotion.emphasized,
                builder: (BuildContext context, double value, Widget? child) {
                  return Text(
                    '${arabicDigits('${value.round()}')} '
                    'من ${arabicDigits('${categories.length}')}',
                    style: AppTypography.textTheme.labelSmall?.copyWith(
                      color: picked > 0 ? AppColors.brassSoft : AppColors.creamMuted,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        SizedBox(
          height: 132,
          child: ShaderMask(
            // The row scrolls sideways, so a card at the edge is always cut
            // mid-shape. Fading the cut edge tells the eye the row continues
            // instead of ending in a slice, and the soft edge on the other side
            // keeps a scrolled row from stopping dead against the margin.
            // Plain Alignment, not AlignmentDirectional: a shader has no text
            // direction to resolve against, and the directional form left the
            // mask painting nothing and the whole row invisible.
            shaderCallback: (Rect bounds) => const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: <Color>[
                AppColors.maskClear,
                AppColors.maskSolid,
                AppColors.maskSolid,
                AppColors.maskSoft,
              ],
              stops: <double>[0, 0.085, 0.9, 1],
            ).createShader(bounds),
            blendMode: BlendMode.dstIn,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              itemCount: categories.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(width: AppSpacing.sm),
              itemBuilder: (BuildContext context, int index) {
                final String name = categories[index];
                return KeyedSubtree(
                  key: keyOf?.call(name),
                  child: QuizCategoryCard(
                    name: name,
                    selected: isSelected(name) && !muted.contains(name),
                    playable: isPlayable(name),
                    onTap: () => onToggle(name),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// One category as a tall card: a single drawing, its name, and a stamp that
/// lands when it is picked.
///
/// Motion, and why it is this motion: the card springs up and forward on select
/// (the tap should feel like picking a card off the table, not toggling a
/// switch), the stamp lands a beat later with a small overshoot, and the icon
/// itself does a short transform - no per-category animation assets. Haptics
/// fire on the commit only, because 21 buzzing chips in a quiet room is noise.
class QuizCategoryCard extends StatefulWidget {
  const QuizCategoryCard({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
    this.playable = true,
    this.width = 112,
  });

  final String name;
  final bool selected;
  final bool playable;
  final VoidCallback onTap;
  final double width;

  @override
  State<QuizCategoryCard> createState() => _QuizCategoryCardState();
}

class _QuizCategoryCardState extends State<QuizCategoryCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final QuizCategoryStyle style = QuizCategoryStyle.of(widget.name);
    // The family's colour, not the category's: one family reads as one thing,
    // and a lone orange drawing in a green row reads as "this one is different"
    // when all it means is that it is a different category.
    final Color familyColor = QuizCategoryStyle.familyAccent(
      QuizCategoryTable.of(widget.name).group,
    );
    // The card shows the label, the bank name stays the key.
    final String label = QuizCategoryTable.of(widget.name).full;
    final bool on = widget.selected;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: () {
        unawaited(HapticFeedback.selectionClick());
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1,
        duration: AppMotion.instant,
        curve: AppMotion.standard,
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.emphasized,
          width: widget.width,
          // Zero padding on purpose: without it a Container insets its child by
          // the decoration's border, so a picked card (1.4 px border) had 2.8 px
          // less room than an unpicked one (1 px) and the column overflowed by
          // 0.8 px at 412. The layout must not depend on a half-pixel of border.
          padding: EdgeInsets.zero,
          transform: Matrix4.translationValues(0, on ? -4 : 0, 0),
          decoration: BoxDecoration(
            // Flat surfaces only: a colour and a hairline, never a gold gradient.
            color: on ? AppColors.surfaceHigh : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            // Brass means "chosen". Green is already taken: the answer plates
            // fill green when a player is right, so a green selection state
            // would say "correct" to anyone who has played one round.
            border: Border.all(
              color: on ? AppColors.brass.withValues(alpha: 0.85) : AppColors.hairline,
              width: on ? 1.4 : 1,
            ),
            boxShadow: <BoxShadow>[
              // Two light sources, not a glow: a lift shadow under the card and
              // a hairline of light along its top edge.
              BoxShadow(
                color: AppColors.shadow,
                blurRadius: on ? 22 : 12,
                offset: Offset(0, on ? 12 : 7),
              ),
              if (on)
                BoxShadow(
                  color: AppColors.brass.withValues(alpha: 0.10),
                  blurRadius: 0,
                  spreadRadius: 0,
                ),
            ],
          ),
          child: Stack(
            children: <Widget>[
              // Inner highlight: the card reads as having thickness.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border(
                      top: BorderSide(color: AppColors.cream.withValues(alpha: on ? 0.16 : 0.08)),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _Glyph(style: style, familyColor: familyColor, selected: on),
                    const SizedBox(height: AppSpacing.md),
                    // Two lines reserved whether the name needs one or two, so
                    // cards in a row always sit at the same height.
                    Flexible(
                      child: SizedBox(
                        height: 36,
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.textTheme.labelMedium?.copyWith(
                            color: on ? AppColors.cream : AppColors.creamDim,
                            fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (on) const _Stamp(),
              if (!widget.playable)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The drawing: one flat disc of the category's accent, and the icon doing a
/// short transform when the card is picked.
class _Glyph extends StatelessWidget {
  const _Glyph({required this.style, required this.familyColor, required this.selected});

  final QuizCategoryStyle style;
  final Color familyColor;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.spring,
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppColors.brass.withValues(alpha: 0.16) : AppColors.surfaceRaised,
        border: Border.all(
          color: selected ? AppColors.brass.withValues(alpha: 0.60) : AppColors.hairline,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // The brass ring draws itself on select instead of fading in: a ring
          // that sweeps reads as "marked", a ring that fades reads as a state.
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: selected ? 1 : 0),
            duration: AppMotion.slow,
            curve: AppMotion.emphasized,
            builder: (BuildContext context, double t, Widget? child) {
              return CustomPaint(
                size: const Size(46, 46),
                painter: _RingPainter(progress: t),
              );
            },
          ),
          AnimatedRotation(
            // A quarter turn on select: enough to read as "this one moved",
            // small enough that a row of them never looks like a loading spinner.
            turns: selected ? 0.25 : 0,
            duration: AppMotion.slow,
            curve: AppMotion.emphasized,
            child: Icon(
              style.icon,
              size: 23,
              // The category keeps its own colour as a quiet tint on the drawing
              // only - never as a fill, and never as the thing that says "picked".
              // The family's colour, picked or not: the ring, the border and the
              // check are what say "picked". A selected drawing that changed hue
              // made one card in a row look like a different family.
              color: familyColor.withValues(alpha: selected ? 1 : 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

/// The ring that sweeps around a picked category's drawing.
class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) {
      return;
    }
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = AppColors.brass.withValues(alpha: 0.9);
    final Rect rect = Offset.zero & size;
    canvas.drawArc(rect.deflate(1), -math.pi / 2, 2 * math.pi * progress, false, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) => oldDelegate.progress != progress;
}

/// The stamp that lands on a picked card. Scale-in with a small overshoot and a
/// fixed tilt, so it reads as ink pressed by a hand rather than a badge fading
/// in.
class _Stamp extends StatelessWidget {
  const _Stamp();

  @override
  Widget build(BuildContext context) {
    return PositionedDirectional(
      top: 6,
      start: 6,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: AppMotion.slow,
        curve: Curves.easeOutBack,
        builder: (BuildContext context, double t, Widget? child) {
          return Transform.rotate(
            angle: -0.18,
            child: Transform.scale(scale: t, child: child),
          );
        },
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.brass,
            border: Border.all(color: AppColors.ink.withValues(alpha: 0.25)),
          ),
          child: const Icon(Icons.check_rounded, size: 14, color: AppColors.ink),
        ),
      ),
    );
  }
}
