import 'package:family_quiz/core/widgets/round_review.dart';
import 'package:family_quiz/core/widgets/victory_burst.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_sfx.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_card.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_room.dart';
import 'package:material_ui/material_ui.dart';

/// The cheque, where a test can find the thing that moves: the drop is the one
/// animation on this screen, and «the cheque animates» is only true if the
/// widget that carries the offset is the one being measured.
const Key kMillionaireChequeKey = Key('millionaire-cheque');

/// How a run ended: won, walked away, or fell.
class MillionaireEndScreen extends StatefulWidget {
  const MillionaireEndScreen({
    super.key,
    required this.game,
    required this.onPlayAgain,
    required this.onExit,
    this.sfx,
  });

  final MillionaireGame game;
  final VoidCallback onPlayAgain;
  final VoidCallback onExit;

  /// The show's sound. The ending cue belongs to this screen and nowhere else:
  /// the question screen hands the run over the moment it finishes, so a cue
  /// played there lands on top of this one.
  final MillionaireSfx? sfx;

  @override
  State<MillionaireEndScreen> createState() => _MillionaireEndScreenState();
}

class _MillionaireEndScreenState extends State<MillionaireEndScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cheque = AnimationController(
    vsync: this,
    duration: MillionaireTiming.cheque,
  );

  @override
  void initState() {
    super.initState();
    // A loss already sounded at the reveal. Only a payout gets a second cue.
    if (widget.game.outcome != MillionaireOutcome.lost) {
      widget.sfx?.play(MillionaireCue.bank);
    }
    _cheque.forward();
  }

  @override
  void dispose() {
    _cheque.dispose();
    super.dispose();
  }

  MillionaireGame get game => widget.game;

  String get _title {
    return switch (game.outcome) {
      MillionaireOutcome.won => MillionaireStrings.resultWin,
      MillionaireOutcome.walked => MillionaireStrings.resultWalk,
      MillionaireOutcome.lost || MillionaireOutcome.none => MillionaireStrings.resultLoss,
    };
  }

  String get _note {
    return switch (game.outcome) {
      MillionaireOutcome.won => MillionaireStrings.resultWin,
      MillionaireOutcome.walked => MillionaireStrings.resultSafety,
      MillionaireOutcome.lost =>
        game.banked == 0 ? MillionaireStrings.resultZero : MillionaireStrings.resultSafety,
      MillionaireOutcome.none => MillionaireStrings.resultZero,
    };
  }

  Color get _accent {
    return switch (game.outcome) {
      MillionaireOutcome.won => MillionairePalette.amber,
      MillionaireOutcome.walked => MillionairePalette.amberLit,
      MillionaireOutcome.lost || MillionaireOutcome.none => MillionairePalette.coral,
    };
  }

  /// The rung the money was actually kept at, when it is one of the havens.
  List<ReviewEntry> _review() {
    final List<MillionaireQuestion> questions = game.completedQuestions;
    return <ReviewEntry>[
      for (final (int i, MillionaireQuestion q) in questions.indexed)
        ReviewEntry(
          heading: q.prompt,
          success: i < questions.length - 1 || game.outcome != MillionaireOutcome.lost,
          detail: <String>[
            if (i == questions.length - 1 &&
                game.outcome == MillionaireOutcome.lost &&
                game.chosen != null &&
                q.choices.asMap().containsKey(game.chosen))
              'اختيارك  ${q.choices[game.chosen!]}',
            'الإجابة  ${q.answer}',
            millionaireMoneyWithPound(kMillionaireAmounts[i]),
          ].join('\n'),
        ),
    ];
  }

  int? get _bankedRung {
    if (game.banked <= 0) {
      return null;
    }
    for (final int rung in kMillionaireSafeRungs) {
      if (kMillionaireAmounts[rung - 1] == game.banked) {
        return rung;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    // The same split the question screen uses: a short phone gives the room a
    // window, not a third of the screen.
    final bool narrow = size.width < 360;
    final double stageHeight = size.height * (narrow ? 0.17 : 0.30);

    return VictoryBurst(
      active: game.outcome == MillionaireOutcome.won,
      child: MillionaireRoom(
        stageHeight: stageHeight,
        // Nothing is being held back any more: the run is over, so the set keeps
        // its full light and only the outcome colour changes.
        dim: const AlwaysStoppedAnimation<double>(1),
        level: game.rung,
        beat: 0,
        backdropAlignment: narrow ? const Alignment(0, 0.25) : Alignment.topCenter,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, stageHeight * (narrow ? 0.42 : 0.55), 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  _title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _accent,
                    fontSize: narrow ? 24 : 30,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                    shadows: const <Shadow>[
                      Shadow(
                        color: MillionairePalette.titleShadow,
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: narrow ? 10 : 16),
                AnimatedBuilder(
                  animation: _cheque,
                  builder: (BuildContext context, Widget? child) {
                    final double t = MillionaireTiming.chequeCurve.transform(_cheque.value);
                    return Opacity(
                      key: kMillionaireChequeKey,
                      opacity: _cheque.value.clamp(0.0, 1.0),
                      child: Transform.translate(offset: Offset(0, -34 * (1 - t)), child: child),
                    );
                  },
                  child: _Cheque(
                    amount: millionaireMoneyWithPound(game.banked),
                    // The note explains the number; when the outcome's own line
                    // says the same words as the title, it is a stutter, not an
                    // explanation.
                    note: _note == _title ? null : _note,
                    rung: MillionaireStrings.rung(game.rung, kMillionaireRungCount),
                    accent: _accent,
                    narrow: narrow,
                  ),
                ),
                SizedBox(height: narrow ? 10 : 16),
                Expanded(
                  child: MillionaireLadderCard(
                    litRung: game.rung,
                    bankedRung: _bankedRung,
                    accent: _accent,
                    dimAbove: game.outcome != MillionaireOutcome.won,
                  ),
                ),
                SizedBox(height: narrow ? 10 : 14),
                LozengePlate(
                  label: MillionaireStrings.playAgain,
                  prominent: true,
                  height: narrow ? 48 : 54,
                  fontSize: narrow ? 15 : 16,
                  onTap: widget.onPlayAgain,
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(child: RoundReview(entries: _review())),
                    Expanded(
                      child: LozengePlate(
                        label: MillionaireStrings.exit,
                        // 44, not 42: a 320 px phone gave the way out a target
                        // two pixels under the floor, which is the only control
                        // on the screen that ends the run.
                        height: narrow ? 44 : 46,
                        fontSize: narrow ? 13 : 14,
                        opacity: 0.9,
                        onTap: widget.onExit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The cheque: the one cream object in the mode, because the money is paper.
///
/// It carries the amount, the reason, and the rung the run stopped on. The
/// shape is the mode's lozenge, not a rounded rectangle: the brief allows one
/// shape, and a cheque is not an excuse for a second.
class _Cheque extends StatelessWidget {
  const _Cheque({
    required this.amount,
    this.note,
    required this.rung,
    required this.accent,
    required this.narrow,
  });

  final String amount;
  final String? note;
  final String rung;
  final Color accent;
  final bool narrow;

  static const Color _ink = MillionairePalette.navy;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: CustomPaint(painter: _ChequeShadow(accent: accent)),
        ),
        ClipPath(
          clipper: const LozengeShape(point: 20),
          child: Container(
            color: accent.withValues(alpha: 0.9),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: ClipPath(
                clipper: const LozengeShape(point: 19),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 22, vertical: narrow ? 12 : 16),
                  color: MillionairePalette.cream,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        MillionaireStrings.resultTotal,
                        style: TextStyle(
                          color: _ink.withValues(alpha: 0.62),
                          fontSize: narrow ? 10 : 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          amount,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _ink,
                            fontSize: narrow ? 32 : 40,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                      ),
                      if (note != null) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          note!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _ink.withValues(alpha: 0.74),
                            fontSize: narrow ? 11 : 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        rung,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _ink.withValues(alpha: 0.5),
                          fontSize: narrow ? 10 : 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The cheque's shadow, drawn along the lozenge and not along a box: a rounded
/// rectangle under a lozenge is a second shape, and the mode has one.
class _ChequeShadow extends CustomPainter {
  const _ChequeShadow({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = const LozengeShape(point: 20).getClip(size);
    canvas.drawShadow(path, MillionairePalette.chequeShadow, 9, false);
    canvas.drawPath(
      path,
      Paint()
        ..color = accent.withValues(alpha: 0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
  }

  @override
  bool shouldRepaint(_ChequeShadow oldDelegate) => oldDelegate.accent != accent;
}
