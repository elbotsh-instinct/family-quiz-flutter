import 'dart:async';
import 'dart:math';

import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/features/hangman/hangman_strings.dart';
import 'package:family_quiz/features/hangman/model/hangman_round.dart';
import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:family_quiz/features/hangman/widgets/copybook_page.dart';
import 'package:family_quiz/features/hangman/widgets/gallows_figure.dart';
import 'package:family_quiz/features/hangman/widgets/letter_strip.dart';
import 'package:family_quiz/features/hangman/widgets/paper_button.dart';
import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:family_quiz/features/hangman/widgets/word_line.dart';
import 'package:family_quiz/features/hangman/widgets/wrong_letters_row.dart';
import 'package:material_ui/material_ui.dart';

/// The page the round is played on.
///
/// One sheet, and everything the player needs on it, in the order the eye
/// wants it: what this round is, the drawing, the letters already spent, the
/// word - the biggest thing after the drawing - and the printed alphabet he
/// answers with. Nothing is a card and nothing floats: a card on this page would
/// break the one thing the mode is.
class HangmanRoundScreen extends StatefulWidget {
  const HangmanRoundScreen({
    super.key,
    required this.round,
    required this.onPlayAgain,
    required this.onExit,
    this.playAgainLabel = HangmanStrings.playAgain,
  });

  final HangmanRound round;

  /// A new round in the same mode: another word from the computer, or the phone
  /// handed back to the setter.
  final VoidCallback onPlayAgain;

  final VoidCallback onExit;

  final String playAgainLabel;

  @override
  State<HangmanRoundScreen> createState() => _HangmanRoundScreenState();
}

class _HangmanRoundScreenState extends State<HangmanRoundScreen> {
  HangmanStatus _lastStatus = HangmanStatus.playing;

  @override
  void initState() {
    super.initState();
    _lastStatus = widget.round.status;
    widget.round.addListener(_onRoundChanged);
  }

  @override
  void didUpdateWidget(covariant HangmanRoundScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.round != widget.round) {
      oldWidget.round.removeListener(_onRoundChanged);
      widget.round.addListener(_onRoundChanged);
      _lastStatus = widget.round.status;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The frame is the page's furniture and it arrives before the first stroke:
    // decoded here rather than when it is first painted, so the drawing opens on
    // a page that already has a gallows on it instead of on a blank sheet that
    // fills in a moment later.
    for (final String asset in <String>[
      'assets/hangman/frame.png',
      'assets/hangman/frame-head.png',
      GallowsFigure.loopAsset,
    ]) {
      unawaited(precacheImage(AssetImage(asset), context));
    }
  }

  @override
  void dispose() {
    widget.round.removeListener(_onRoundChanged);
    super.dispose();
  }

  void _onRoundChanged() {
    final HangmanStatus status = widget.round.status;
    if (status == _lastStatus) {
      return;
    }
    _lastStatus = status;
    switch (status) {
      case HangmanStatus.won:
        unawaited(SoundService.instance.play(SoundCue.win));
      case HangmanStatus.lost:
        unawaited(SoundService.instance.play(SoundCue.stingWrong));
      case HangmanStatus.playing:
        break;
    }
  }

  void _guess(String letter) {
    final bool? correct = widget.round.guess(letter);
    if (correct == null) {
      return;
    }
    unawaited(SoundService.instance.play(correct ? SoundCue.fxRing : SoundCue.fxThud));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.round,
      builder: (BuildContext context, Widget? child) {
        final HangmanRound round = widget.round;
        final bool over = round.isOver;
        return CopybookPage(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              // The page decides every size from the room it has, and the
              // arithmetic is exact rather than hopeful: the strip gets a cell
              // size worked out from what is left after the drawing has kept a
              // share of the page, so no child can push another off the sheet.
              // The word is the second-largest thing here; the strip is an input
              // device and takes the remainder.
              const double headHeight = 44;
              const double gapUnderHead = 6;
              const double gapAboveWord = 8;
              const double gapAboveStrip = 8;
              const double stripLabel = 22;
              // One size for the word, worked out from how many letters it has
              // and not from how many have been found: a word whose letters
              // change size as it is guessed is a word the player has to find
              // his place in again every time.
              final int slots = round.view.length;
              final double letterSize =
                  min(40.0, (constraints.maxWidth - 16) / (slots * 1.34)).clamp(18.0, 40.0);
              final double wordHeight = letterSize * 1.9;
              // The wrong letters keep a band of their own whether or not there
              // are any yet, so the word under them never moves when the first
              // guess is made.
              final double wrongHeight = letterSize * 0.86;
              final double fixed =
                  headHeight + gapUnderHead + wrongHeight + gapAboveWord + wordHeight + gapAboveStrip + stripLabel;
              final double available = constraints.maxHeight - fixed;
              // The strip is three printed rows; it takes what it needs and the
              // drawing takes a share of the page rather than all of it, so the
              // gallows never towers over the word the player is reading.
              double stripCell = (constraints.maxWidth / 10).clamp(18.0, 34.0);
              if (available - stripCell * 3 < constraints.maxHeight * 0.30) {
                stripCell = ((available - constraints.maxHeight * 0.30) / 3).clamp(14.0, stripCell);
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _PageHead(round: round),
                  const SizedBox(height: 6),
                  Expanded(child: GallowsFigure(stage: round.stage)),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: wrongHeight,
                    child: WrongLettersRow(
                      letters: round.wrongLetters,
                      // One size in the margin whatever the word's length: the
                      // band is the page's record of the round, and a record
                      // written at a different size every round is a different
                      // page every round.
                      size: 26,
                      label: HangmanStrings.wrongMargin,
                    ),
                  ),
                  const SizedBox(height: 8),
                  WordLine(
                    slots: over ? _revealed(round) : round.view,
                    letterSize: letterSize,
                    animate: !over,
                    // No rubbed-out paper before the first guess: the page is
                    // clean until he writes on it.
                    smudges: round.tried.isNotEmpty,
                  ),
                  const SizedBox(height: 8),
                  if (!over)
                    LetterStrip(
                      onGuess: _guess,
                      wrong: round.wrongLetters.toSet(),
                      correct: round.guessed,
                      cellSize: stripCell,
                    )
                  else
                    _RoundOver(
                      round: round,
                      onPlayAgain: widget.onPlayAgain,
                      onExit: widget.onExit,
                      playAgainLabel: widget.playAgainLabel,
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  /// The whole word, for the end of a round. Before the end nothing calls this.
  List<HangmanSlotView> _revealed(HangmanRound round) {
    return round.secret.view(round.secret.keys);
  }
}

/// The top of the page: what this round is.
///
/// No tally marks. They counted the same thing the drawing counts, and an
/// unlabelled row of strokes beside a drawing reads as decoration; the figure is
/// the counter.
class _PageHead extends StatelessWidget {
  const _PageHead({required this.round});

  final HangmanRound round;

  @override
  Widget build(BuildContext context) {
    final String? category = round.category;
    return SizedBox(
      height: 44,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            category == null ? HangmanStrings.turnGuesser : HangmanStrings.categoryLabel,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5,
              height: 1.4,
              color: PaperColors.printed.withValues(alpha: 0.8),
            ),
          ),
          Text(
            category ?? HangmanStrings.modeTitle,
            style: const TextStyle(
              fontFamily: 'Baloo',
              fontWeight: FontWeight.w700,
              fontSize: 18,
              height: 1.3,
              color: PaperColors.graphite,
            ),
          ),
        ],
      ),
    );
  }
}

/// The bottom of the page once the round is decided.
class _RoundOver extends StatelessWidget {
  const _RoundOver({
    required this.round,
    required this.onPlayAgain,
    required this.onExit,
    required this.playAgainLabel,
  });

  final HangmanRound round;
  final VoidCallback onPlayAgain;
  final VoidCallback onExit;
  final String playAgainLabel;

  @override
  Widget build(BuildContext context) {
    final bool won = round.status == HangmanStatus.won;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            SizedBox(
              width: 74,
              height: 40,
              child: CustomPaint(
                painter: _VerdictPainter(won: won),
                child: Center(
                  // A win is circled round its own word; a loss is a red cross
                  // beside the verdict, not across it - a mark that eats the
                  // words it marks is a mark nobody can read.
                  child: won
                      ? const Text(
                          HangmanStrings.winMark,
                          style: TextStyle(
                            fontFamily: 'Hand',
                            fontSize: 22,
                            height: 1.3,
                            color: PaperColors.redPencil,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    won ? HangmanStrings.winTitle : HangmanStrings.loseTitle,
                    style: const TextStyle(
                      fontFamily: 'Baloo',
                      fontWeight: FontWeight.w700,
                      fontSize: 19,
                      height: 1.35,
                      color: PaperColors.graphite,
                    ),
                  ),
                  Text(
                    '${HangmanStrings.theWordWas}: ${round.answer}',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.5,
                      color: PaperColors.graphiteSoft,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: PaperButton(
                label: playAgainLabel,
                emphasis: true,
                onPressed: onPlayAgain,
                height: 48,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PaperButton(label: HangmanStrings.backToMenu, onPressed: onExit, height: 48),
            ),
          ],
        ),
      ],
    );
  }
}

/// The teacher's mark: a ring round a win, a cross beside a loss, in red pencil.
class _VerdictPainter extends CustomPainter {
  _VerdictPainter({required this.won});

  final bool won;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    if (!won) {
      drawPencilLine(
        canvas,
        Offset(size.width * 0.18, size.height * 0.22),
        Offset(size.width * 0.82, size.height * 0.78),
        seed: 441,
        color: PaperColors.redPencil,
        width: 2.2,
        opacity: 0.9,
      );
      drawPencilLine(
        canvas,
        Offset(size.width * 0.82, size.height * 0.24),
        Offset(size.width * 0.18, size.height * 0.76),
        seed: 442,
        color: PaperColors.redPencil,
        width: 2.2,
        opacity: 0.9,
      );
      return;
    }
    final Rect bounds = Rect.fromLTRB(4, 4, size.width - 4, size.height - 4);
    final Path ring = Path();
    const int steps = 26;
    for (int i = 0; i <= steps; i++) {
      final double t = i / steps;
      final double angle = -pi / 2 + t * pi * 2.1;
      final Offset point = Offset(
        bounds.center.dx + cos(angle) * bounds.width / 2,
        bounds.center.dy + sin(angle) * bounds.height / 2,
      );
      if (i == 0) {
        ring.moveTo(point.dx, point.dy);
      } else {
        ring.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round
        ..color = PaperColors.redPencil.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(covariant _VerdictPainter oldDelegate) => oldDelegate.won != won;
}
