import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:material_ui/material_ui.dart';

/// The four lifelines, as medals: one row across the whole width, never a
/// button grid.
///
/// Every medal is live when a round starts; the strike is the mark of a medal
/// already spent, and it only appears after the tap that spends it.
class MillionaireMedalRow extends StatelessWidget {
  const MillionaireMedalRow({
    super.key,
    required this.lifelines,
    required this.isUsed,
    required this.onUse,
    this.enabled = true,
    this.disc = 56,
  });

  /// The medallion's diameter. A narrow phone narrows it: four discs that do
  /// not fit their row draw outside it, and the first one lands under the rail.
  final double disc;

  final List<MillionaireLifeline> lifelines;
  final bool Function(MillionaireLifeline) isUsed;
  final void Function(MillionaireLifeline) onUse;
  final bool enabled;

  static String labelOf(MillionaireLifeline lifeline) => switch (lifeline) {
    MillionaireLifeline.fiftyFifty => MillionaireStrings.lfFifty,
    MillionaireLifeline.phone => MillionaireStrings.lfPhone,
    MillionaireLifeline.audience => MillionaireStrings.lfAudience,
    MillionaireLifeline.change => MillionaireStrings.lfChange,
    MillionaireLifeline.choices => MillionaireStrings.lfChoices,
    MillionaireLifeline.hint => MillionaireStrings.lfHint,
  };

  /// How long the strike line takes to walk across a spent medal.
  static const Duration strike = Duration(milliseconds: 260);

  /// The mark inside the medallion. The name lives under it, never squeezed
  /// into the circle.
  ///
  /// 50:50 has no Material icon, and the words do not belong in the circle: when
  /// the label itself was drawn there the medal said «خمسين خمسين» twice, once
  /// on the face and once underneath. So it gets a drawn mark instead — a disc
  /// halved, one side filled, which is the lifeline's meaning and not its name.
  static IconData? markOf(MillionaireLifeline lifeline) => switch (lifeline) {
    MillionaireLifeline.fiftyFifty => null,
    MillionaireLifeline.phone => Icons.phone_in_talk_rounded,
    MillionaireLifeline.audience => Icons.groups_rounded,
    MillionaireLifeline.change => Icons.autorenew_rounded,
    MillionaireLifeline.choices => Icons.filter_alt_rounded,
    MillionaireLifeline.hint => Icons.lightbulb_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final MillionaireLifeline lifeline in lifelines)
          Expanded(
            child: Padding(
              // 2, not 5: the four medals share the row's width, and 5 px a
              // side left «الجمهور» 43 px of a 47.65 px word at 320, so the
              // label was scaled down 10% to fit a gap the row did not need.
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: GameMotion(
                event: isUsed(lifeline),
                beat: MotionBeat.pulse,
                onMount: false,
                child: _Medal(
                  key: Key('lifeline.${lifeline.name}'),
                  disc: disc,
                  label: labelOf(lifeline),
                  mark: markOf(lifeline),
                  used: isUsed(lifeline),
                  onTap: enabled && !isUsed(lifeline) ? () => onUse(lifeline) : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Medal extends StatelessWidget {
  const _Medal({
    super.key,
    required this.disc,
    required this.label,
    required this.mark,
    required this.used,
    this.onTap,
  });

  final double disc;
  final String label;
  final IconData? mark;
  final bool used;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final double disc = this.disc;
    return Semantics(
      button: onTap != null,
      enabled: !used,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: disc,
              height: disc,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        center: Alignment(0.3, -0.55),
                        radius: 1.1,
                        colors: <Color>[
                          MillionairePalette.medalFaceTop,
                          MillionairePalette.medalFaceGlow,
                          MillionairePalette.medalFaceBottom,
                        ],
                        stops: <double>[0, 0.4, 0.8],
                      ),
                      border: Border.all(
                        color: MillionairePalette.amber.withValues(alpha: used ? 0.28 : 0.8),
                        width: 1.2,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: MillionairePalette.amber.withValues(alpha: used ? 0.1 : 0.3),
                          blurRadius: 0,
                          spreadRadius: 2,
                        ),
                        const BoxShadow(
                          color: MillionairePalette.castShadow,
                          blurRadius: 12,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              MillionairePalette.medalRimOn,
                              MillionairePalette.medalRimOff,
                              MillionairePalette.labelShadow,
                            ],
                            stops: <double>[0, 0.25, 1],
                          ),
                        ),
                        child: Center(
                          child: mark == null
                              ? CustomPaint(
                                  size: const Size.square(22),
                                  painter: _HalfMarkPainter(
                                    color: MillionairePalette.cream.withValues(
                                      alpha: used ? 0.4 : 0.95,
                                    ),
                                  ),
                                )
                              : Icon(
                                  mark,
                                  size: 24,
                                  color: MillionairePalette.cream.withValues(
                                    alpha: used ? 0.4 : 0.95,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (used)
                    // The strike walks across the medal instead of appearing:
                    // a spent lifeline should look like something being crossed
                    // out, not like a state that was always there.
                    ClipOval(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: MillionaireMedalRow.strike,
                        curve: Curves.easeOut,
                        builder: (BuildContext context, double t, Widget? child) =>
                            CustomPaint(painter: _StrikePainter(progress: t)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            // One line, always. A wrapped label in an icon row grows the row
            // past the bottom of the screen: «غير السؤال» broke into two lines
            // and the second one sat on the phone's edge at every width. The
            // name is scaled down to the column instead of wrapping, so the row
            // keeps a height the layout can budget for.
            SizedBox(
              width: disc + 12,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: MillionairePalette.cream.withValues(alpha: used ? 0.4 : 0.92),
                    // 10 px drew a ٥ and a ٠ as the same circle, so «٥٠:٥٠» read
                    // as «٠٠:٥٠» — a lifeline read as a clock.
                    fontSize: MillionaireType.bodyLarge,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    decoration: used ? TextDecoration.lineThrough : null,
                    decorationColor: MillionairePalette.cream.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StrikePainter extends CustomPainter {
  const _StrikePainter({required this.progress});

  /// 0 = not started, 1 = the line is all the way across.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) {
      return;
    }
    final double start = size.width * 0.16;
    final double end = size.width * 0.84;
    canvas.drawLine(
      Offset(start, size.height / 2),
      Offset(start + (end - start) * progress.clamp(0.0, 1.0), size.height / 2),
      Paint()
        ..color = MillionairePalette.cream.withValues(alpha: 0.8)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StrikePainter oldDelegate) => oldDelegate.progress != progress;
}

/// The 50:50 mark: a disc split down the middle, one half solid.
class _HalfMarkPainter extends CustomPainter {
  const _HalfMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect disc = Offset.zero & size;
    final Paint outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color;
    final Paint fill = Paint()..color = color;
    canvas.drawArc(disc.deflate(0.8), 0, 3.141592653589793, true, fill);
    canvas.drawCircle(disc.center, size.width / 2 - 0.8, outline);
    canvas.drawLine(
      Offset(size.width / 2, 0.8),
      Offset(size.width / 2, size.height - 0.8),
      outline,
    );
  }

  @override
  bool shouldRepaint(_HalfMarkPainter oldDelegate) => oldDelegate.color != color;
}
