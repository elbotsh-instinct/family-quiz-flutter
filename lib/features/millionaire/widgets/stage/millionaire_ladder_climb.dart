import 'dart:async';

import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:material_ui/material_ui.dart';

/// «صعود السلم»: the ladder takes the screen and the light climbs one rung.
///
/// The design page fixes it at 420 ms ease-out for the climb itself, and the
/// cue is the rung's own sound. It is the player's reward for a right answer, so
/// it is the one moment the ladder is allowed in front of everything else.
class MillionaireLadderClimb extends StatefulWidget {
  const MillionaireLadderClimb({
    super.key,
    required this.from,
    required this.to,
    required this.onDone,
  });

  final int from;
  final int to;
  final VoidCallback onDone;

  /// The climb, then a beat to read it, then the room comes back.
  static const Duration climb = Duration(milliseconds: 420);
  static const Duration hold = Duration(milliseconds: 320);
  static const Duration fade = Duration(milliseconds: 220);

  @override
  State<MillionaireLadderClimb> createState() => _MillionaireLadderClimbState();
}

class _MillionaireLadderClimbState extends State<MillionaireLadderClimb>
    with TickerProviderStateMixin {
  late final AnimationController _climb = AnimationController(
    vsync: this,
    duration: MillionaireLadderClimb.climb,
  );
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: MillionaireLadderClimb.fade,
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    await _climb.forward().whenComplete(() async {
      await Future<void>.delayed(MillionaireLadderClimb.hold);
      if (!mounted) {
        return;
      }
      await _fade.reverse();
      if (mounted) {
        widget.onDone();
      }
    });
  }

  @override
  void dispose() {
    _climb.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: FadeTransition(
        opacity: _fade,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final Size size = constraints.biggest;
            final double boardHeight = size.height * 0.72;
            final double top = (size.height - boardHeight) / 2;
            final double rowHeight = boardHeight / kMillionaireRungCount;
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: ColoredBox(color: MillionairePalette.navy.withValues(alpha: 0.94)),
                ),
                Positioned(
                  top: top,
                  left: 0,
                  right: 0,
                  height: boardHeight,
                  child: Column(
                    children: <Widget>[
                      for (int level = kMillionaireRungCount; level >= 1; level -= 1)
                        Expanded(
                          child: _ClimbRow(level: level, reached: widget.to),
                        ),
                    ],
                  ),
                ),
                AnimatedBuilder(
                  animation: _climb,
                  builder: (BuildContext context, Widget? child) {
                    final double t = Curves.easeOut.transform(_climb.value);
                    final double level = widget.from + (widget.to - widget.from) * t;
                    return Positioned(
                      top: top + (kMillionaireRungCount - level) * rowHeight + rowHeight / 2 - 2,
                      left: 0,
                      right: 0,
                      child: child!,
                    );
                  },
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[
                          MillionairePalette.amber.withValues(alpha: 0),
                          MillionairePalette.amber,
                          MillionairePalette.amber.withValues(alpha: 0),
                        ],
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: MillionairePalette.amber.withValues(alpha: 0.7),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ClimbRow extends StatelessWidget {
  const _ClimbRow({required this.level, required this.reached});

  final int level;
  final int reached;

  @override
  Widget build(BuildContext context) {
    final bool isSafe = kMillionaireSafeRungs.contains(level);
    final bool isReached = level == reached;
    final Color tone = isReached
        ? MillionairePalette.amber
        : isSafe
        ? MillionairePalette.gold
        : MillionairePalette.cream.withValues(alpha: 0.45);
    return Row(
      children: <Widget>[
        // The safe havens carry a gold diamond as well as the gold colour: a
        // colour alone reads as an accident, a mark reads as a category.
        SizedBox(
          width: 14,
          child: isSafe
              ? Center(
                  child: Transform.rotate(
                    angle: 0.7854,
                    child: Container(width: 6, height: 6, color: MillionairePalette.gold),
                  ),
                )
              : null,
        ),
        SizedBox(
          width: 46,
          child: Text(
            millionaireCount(level),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tone,
              fontSize: MillionaireType.body,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Expanded(
          child: Text(
            millionaireMoneyWithPound(kMillionaireAmounts[level - 1]),
            style: TextStyle(
              color: tone,
              fontSize: isReached ? 15 : 13,
              fontWeight: isReached ? FontWeight.w900 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
