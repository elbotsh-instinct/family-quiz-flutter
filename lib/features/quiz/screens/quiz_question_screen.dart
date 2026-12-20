import 'dart:async';

import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/core/widgets/bank_picture.dart';
import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/core/widgets/screen_frame.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_lifeline_bar.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_team_bar.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_timer_ring.dart';
import 'package:material_ui/material_ui.dart';

/// The question screen: one card, its variants, the lifelines and the two
/// verdict buttons.
///
/// Everything except the answer sheet, the lifelines and the verdict row lives
/// in a scroll view, so a long question or four choices never overflow and the
/// buttons never move. The answer sheet is a sibling *above* the verdict row,
/// never an overlay: that is the port of the live fix where the reveal used to
/// swallow the taps meant for «صح» and «غلط».
class QuizQuestionScreen extends StatefulWidget {
  const QuizQuestionScreen({
    super.key,
    required this.game,
    required this.onToast,
    required this.onExplainLifeline,
  });

  final QuizGame game;
  final void Function(String message) onToast;
  final void Function(int index) onExplainLifeline;

  @override
  State<QuizQuestionScreen> createState() => _QuizQuestionScreenState();
}

class _QuizQuestionScreenState extends State<QuizQuestionScreen> {
  int? _countdown;
  bool _queued = false;
  GameTimer? _beat;

  final ScrollController _scroll = ScrollController();
  /// The choices block, so the purchase can bring it into view.
  final GlobalKey _choicesAnchor = GlobalKey();
  /// The stem's own scroll, used only when the options are pinned.
  final ScrollController _stemScroll = ScrollController();
  bool _stemScrolls = false;
  /// How many steps the stem has given up to fit the pinned band. The question
  /// shrinks before it is ever truncated: a smaller question is still a whole
  /// question, and a cut clause is not.
  int _stemStep = 0;
  bool _moreBelow = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateCue);
  }

  /// The card fades out at its bottom edge instead of being sliced mid-line.
  ///
  /// A fade drawn as an overlay has to guess the colour behind it, and the warm
  /// background is a gradient: the guess left a dark stripe under the last row.
  /// Masking the card's own alpha lets whatever is behind show through, so the
  /// cut line dissolves instead of stopping dead.
  Widget _fadeIfMore(Widget child) {
    // The mask stays in the tree even when there is nothing to fade. Wrapping
    // only while more is below changed the tree's shape at the exact moment the
    // scroll reached its end: the scroll view was rebuilt from scratch, the
    // position went back to 0, the cue turned itself back on, and the card
    // jumped to the top. A constant shape and a fully opaque shader is the same
    // picture without the rebuild.
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) {
        if (!_moreBelow) {
          return const LinearGradient(colors: <Color>[Color(0xFFFFFFFF), Color(0xFFFFFFFF)])
              .createShader(bounds);
        }
        const double fade = 26;
        final double height = bounds.height;
        final double start = height <= fade ? 0 : 1 - fade / height;
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const <Color>[Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          stops: <double>[0, start, 1],
        ).createShader(bounds);
      },
      child: child,
    );
  }

  /// The live build's scroll cue: when the card is taller than the room it has,
  /// it says so with a fade and an arrow instead of leaving a button hidden
  /// below the fold. Ported from qScrollCue in 19-board-and-turns.js.
  void _updateCue() {
    if (!_scroll.hasClients) {
      return;
    }
    final bool more = _scroll.position.maxScrollExtent - _scroll.offset > 6;
    if (more != _moreBelow && mounted) {
      setState(() => _moreBelow = more);
    }
  }

  void _scheduleCue() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateCue();
      }
    });
  }

  @override
  void dispose() {
    _beat?.cancel();
    _scroll.removeListener(_updateCue);
    _scroll.dispose();
    super.dispose();
  }

  QuizGame get game => widget.game;

  /// The live build counts 3-2-1 before the answer appears, and a tap during
  /// the count used to be thrown away. Here the tap is remembered: the answer
  /// appears when the count ends, or straight away if it is pressed again.
  void _reveal() {
    final QuizCurrent? current = game.current;
    if (current == null) {
      return;
    }
    if (current.answerVisible) {
      game.hideAnswer();
      return;
    }
    if (_countdown != null) {
      _queued = true;
      return;
    }
    setState(() => _countdown = 3);
    _beat = GameTimer(const Duration(milliseconds: 420), _beatTick);
  }

  void _beatTick() {
    if (!mounted) {
      return;
    }
    final int? count = _countdown;
    if (count == null) {
      return;
    }
    if (_queued) {
      // A second tap while the count runs: show the answer now instead of
      // making the player wait out the rest of it.
      _beat?.cancel();
      setState(() {
        _countdown = null;
        _queued = false;
      });
      unawaited(SoundService.instance.play(SoundCue.stamp));
      game.revealAnswer();
      return;
    }
    if (count > 1) {
      setState(() => _countdown = count - 1);
      _beat = GameTimer(const Duration(milliseconds: 420), _beatTick);
      return;
    }
    setState(() {
      _countdown = null;
      _queued = false;
    });
    unawaited(SoundService.instance.play(SoundCue.stamp));
    game.revealAnswer();
  }

  @override
  Widget build(BuildContext context) {
    final QuizCurrent? current = game.current;
    if (current == null) {
      return const SizedBox.shrink();
    }
    final bool challenge = current.challengeStep != 0;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints outer) {
        final bool compact = outer.maxWidth <= 360 || outer.maxHeight <= 600;
        return _body(context, current, challenge, compact);
      },
    );
  }

  Widget _body(BuildContext context, QuizCurrent current, bool challenge, bool compact) {
    // The frame owns the band and the bottom safe area. The host above supplies
    // the top bar and the background but deliberately leaves the bottom inset
    // alone, so without this the verdict row sits under the gesture bar on the
    // phones that have one.
    return ScreenFrame.contentOnly(
      padding: false,
      content: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          // 24 px under the verdict row, not 8: at 8 the row's last pixel sat 8 px
          // off the bottom edge and read as clipped even though nothing was cut.
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            QuizSlimScoreBar(game: game),
            SizedBox(height: compact ? AppSpacing.xs : AppSpacing.sm),
            _headerBlock(context, current, compact),
            SizedBox(height: compact ? AppSpacing.xs : AppSpacing.sm),
            Expanded(
              child: Stack(
                children: <Widget>[
                  _fadeIfMore(
                    LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints constraints) {
                        // A long card scrolls inside itself; a short one keeps its
                        // content at the top, so the question always starts right under
                        // the header. The verdict row below never moves either way.
                        _scheduleCue();
                        // Pinned only where the band can hold four rows, the
                        // reveal row and a stem worth reading: 188 px at
                        // 320x568 cannot, and pinning there cost the stem
                        // entirely. Below the line the card keeps scrolling,
                        // which at least keeps the question on the screen.
                        final bool canPin = constraints.maxHeight >= 300;
                        if (canPin &&
                            (current.halved || current.question.optionsAreVerdicts)) {
                          // The options were bought. They are a fixed cost and
                          // must never be clipped or scrolled to: the stem takes
                          // what is left, in its own region, with a fade at both
                          // edges when it does not fit.
                          return _optionsBand(
                            context,
                            current,
                            compact,
                            constraints.maxHeight,
                          );
                        }
                        return SingleChildScrollView(
                          controller: _scroll,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: constraints.maxHeight),
                            // The card is as tall as what is in it, and the reveal
                            // row (or the answer, once it is shown) is part of it
                            // rather than a sibling underneath. A card stretched to
                            // the band with its content at the top was 45% bare
                            // background - the same defect the mini-games start
                            // screen had - and a short card now sits in the middle
                            // of the room it was given, so the leftover is two small
                            // gaps instead of one 400 px block.
                            child: Column(
                              // The card fills the band and spreads its own
                              // content: the question sits in the middle of the
                              // room it was given, the reveal row at its foot.
                              // Anchored at the top: the team pills and the timer
                              // row are one header block, not two blocks with
                              // 170 px between them. What is left over is spent
                              // by the question below, not by the gap above it.
                              // The card sits at the foot of its band, so what is
                              // left over is air above the question - the one
                              // place on this screen where empty space belongs to
                              // something - instead of a gap between the reveal
                              // button and the lifelines below it.
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                _card(context, current, compact),
                                ..._foot(context, current, compact, constraints.maxHeight),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (_moreBelow)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: SizedBox(
                          height: 20,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: AppColors.creamMuted.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (!challenge) ...<Widget>[
              // 8 px, not 0: at 0 the last line of a scrolling card sat against
              // the lifeline row with its bottom half cut off, and a cut letter
              // on a family's phone reads as a broken screen.
              const SizedBox(height: AppSpacing.sm),
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.sizeOf(context).height > 700 ? 76 : 60,
                ),
                child: QuizLifelineBar(
                dense: compact,
                onRestart: game.restartTimer,
                game: game,
                onChoices: _askChoices,
                onChange: _askChange,
                onHint: _askHint,
                onExplain: widget.onExplainLifeline,
              ),
              ),
            ],
            if (!challenge && game.currentPoints() == 0) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              _zeroPointsNotice(),
            ],
            // 24 px, not 4: at 4 a thumb reaching for «صح» landed on the
            // lifeline row above it, spent a lifeline and dropped the question's
            // worth to zero while the cell still took its ✓ — «علّمت والسكور
            // واقف» had no other cause.
            const SizedBox(height: AppSpacing.xl),
            _verdictRow(current, compact),
            // A finger's width under the verdict buttons, plus the gesture bar
            // on the phones that have one: the row was sitting on the bottom
            // edge, which reads as a bar that has been cut off.
            const SizedBox(height: AppSpacing.s12),
            SizedBox(height: MediaQuery.viewPaddingOf(context).bottom),
          ],
        ),
      ),
    );
  }

  /// The header block: what the question is, what it is worth, whose turn it
  /// is and how long is left. One block at the top of the screen, because they
  /// are one thought - and because they were two blocks with 170 px of nothing
  /// between them when the timer lived inside the card.
  Widget _headerBlock(BuildContext context, QuizCurrent current, bool compact) {
    final QuizTeam team = game.team(current.team);
    final QuizCategoryStyle style = QuizCategoryStyle.of(current.question.category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            // The tier dots are not decoration and not a copy of the points:
            // the points pill shows what the question is worth *now*, which
            // halves with «اختيارات» and drops 5 with a hint, so a 30-point
            // question that has been halved and hinted reads 10 and the tier is
            // gone. The dots say the tier itself. They are on both sizes; in
            // compact they sit under the category chip, in the column the ring
            // already makes tall, so they cost no height there.
            // Under the chip, at both sizes. Beside it on the large screen the
            // dots floated a line above the chip and read as something else
            // entirely; under it they read as part of it, which is what they are.
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _categoryChip(style, QuizCategoryTable.labelFor(current.question.category), compact: compact),
                const SizedBox(height: 3),
                _difficultyDots(current.tier.index),
              ],
            ),
            SizedBox(width: compact ? AppSpacing.xs : AppSpacing.sm),
            if (compact)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  child: _whoLine(current, team, compact: true, inline: true),
                ),
              )
            else
              const Spacer(),
            _pointsPill(current, compact: compact),
            if (compact) ...<Widget>[
              const SizedBox(width: AppSpacing.xs),
              _clockRing(
                size: (MediaQuery.sizeOf(context).height * 0.11).clamp(72.0, 112.0),
              ),
            ],
          ],
        ),
        if (!compact) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Row(
            // The ring is 96 tall and the line beside it is one line: level them
            // on the middle, or the team's name floats at the top of a column
            // of nothing.
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(child: _whoLine(current, team, compact: false)),
              ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                _clockRing(size: 96),
              ],
            ],
          ),
        ],
      ],
    );
  }

  /// The ring rebuilds itself when the clock ticks.
  ///
  /// The root used to answer every tick with a whole-subtree setState. The ring
  /// is the only thing on this screen that reads the seconds, so it listens to
  /// the game directly and the world above it stays still.
  Widget _clockRing({required double size}) {
    return ListenableBuilder(
      listenable: game,
      builder: (BuildContext context, Widget? _) {
        final QuizCurrent? c = game.current;
        if (c == null) {
          return const SizedBox.shrink();
        }
        return QuizTimerRing(
          seconds: c.secondsLeft,
          total: QuizGame.questionSeconds,
          running: c.timerRunning,
          onToggle: game.toggleTimer,
          size: size,
        );
      },
    );
  }

  /// The stem above the options, in its own region.
  ///
  /// A long stem used to push the options under the fold, and scrolling them
  /// back cut the first line of the stem in half with no fade. The stem is the
  /// variable here, so it scrolls; the fade is applied only when it actually
  /// overflows, so a stem that fits is drawn whole.
  Widget _stemRegion(
    BuildContext context,
    QuizCurrent current,
    bool compact, {
    bool tight = false,
  }) {
    final Widget scroll = SingleChildScrollView(
      controller: _stemScroll,
      child: _card(
        context,
        current,
        compact,
        includeChoices: false,
        tightStem: tight,
        stemStep: _stemStep,
      ),
    );
    _measureStem();
    if (!_stemScrolls) {
      return scroll;
    }
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0x00FFFFFF),
          Color(0xFFFFFFFF),
          Color(0xFFFFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: <double>[0, 0.12, 0.88, 1],
      ).createShader(bounds),
      child: scroll,
    );
  }

  /// Options pinned, stem in what is left. The card is exactly the band tall,
  /// so nothing here can push a row past the fold.
  Widget _optionsBand(
    BuildContext context,
    QuizCurrent current,
    bool compact,
    double maxHeight,
  ) {
    _moreBelow = false;
    // On a short band the four rows and the reveal row together are taller than
    // the room there is. The rows are what was paid for, so they keep the band
    // and the reveal row travels with the stem instead of pushing a row off the
    // bottom.
    final bool tight = maxHeight < 300;
    final List<Widget> foot = _foot(context, current, compact, maxHeight);
    return SizedBox(
      height: maxHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: _stemRegion(context, current, compact, tight: tight),
          ),
          Padding(
            padding: EdgeInsets.only(top: tight ? 0 : AppSpacing.sm),
            child: _choices(current, compact: compact, tight: tight),
          ),
          ...foot,
        ],
      ),
    );
  }

  /// Whether the stem region actually overflows, measured after layout rather
  /// than guessed: a stem that fits is drawn whole, and only a truncated one is
  /// faded at both edges.
  void _measureStem() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_stemScroll.hasClients) {
        return;
      }
      final bool scrolls = _stemScroll.position.maxScrollExtent > 0.5;
      if (scrolls && _stemStep < 3) {
        setState(() => _stemStep += 1);
        return;
      }
      if (scrolls != _stemScrolls) {
        setState(() => _stemScrolls = scrolls);
      }
    });
  }

  /// What sits under the card: the answer sheet, the reveal row, or the steal
  /// panel. Shared by the scrolling card and the pinned-options card so the two
  /// cannot drift apart.
  List<Widget> _foot(
    BuildContext context,
    QuizCurrent current,
    bool compact,
    double maxHeight,
  ) {
    return <Widget>[
      if (current.answerVisible)
        GameMotion(
          event: current.question.id,
          beat: MotionBeat.land,
          child: _answerSheet(
            current,
            // A short phone sizes the panel to its content: the band there is
            // 241 px and a panel with a floor under it pushed the answer past
            // the fold behind a scroll cue. A tall phone gives it a third of
            // the band, which is the room the answer was missing.
            minHeight: compact ? 0 : (maxHeight * .34).clamp(96.0, 220.0),
          ),
        )
      else if (current.challengeStep == 0)
        _revealRow(compact)
      else if (current.challengeStep == 2)
        _stealPanel(
          current,
          compact: compact,
          minHeight: compact ? 0 : (maxHeight * .42).clamp(96.0, 260.0),
        ),
    ];
  }

  Widget _card(
    BuildContext context,
    QuizCurrent current,
    bool compact, {
    bool includeChoices = true,
    bool tightStem = false,
    int stemStep = 0,
  }) {
    final Question question = current.question;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // «سؤال ٤ من ٦٣» is information a player uses, and it was a 10 px line
        // on the large screen and absent on the small one. It is on both now,
        // at the dense floor, because a count that vanishes with the width is
        // the same defect as one nobody can read.
        ...<Widget>[
          SizedBox(height: compact ? 2 : AppSpacing.xs),
          Text(
            QuizStrings.progress(
              (game.questionsPlayed + 1).clamp(1, game.totalCells * 2),
              game.totalCells * 2,
            ),
            textAlign: TextAlign.center,
            style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
              fontSize: AppDense.small,
            ),
          ),
        ],
        if (current.timeUp)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              QuizStrings.timeUp,
              textAlign: TextAlign.center,
              style: AppTypeSnap.of(AppTypography.textTheme.labelLarge)?.copyWith(color: AppColors.danger),
            ),
          ),
        SizedBox(height: compact ? AppSpacing.xs : AppSpacing.sm),
        if (question.format == QuestionFormat.whoAmI)
          _whoAmIBody(current, compact: compact)
        else ...<Widget>[
          if ((question.prompt ?? '').trim().isNotEmpty)
            GameMotion(
              event: question.id,
              child: _prompt(
                question.prompt!.trim(),
                compact: compact,
                tight: tightStem,
                step: stemStep,
              ),
            ),
          if (question.images.isNotEmpty) _images(question, compact: compact),
        ],
        // While the options are still behind the lifeline the card says so,
        // where the options would be. Silent, it read as a multiple-choice
        // question that had lost its buttons, which is what a player reported.
        if (includeChoices &&
            !current.halved &&
            !question.optionsAreVerdicts &&
            question.choices.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: compact ? AppSpacing.xs : AppSpacing.sm),
            child: Text(
              game.team(current.team).choicesLeft > 0
                  ? QuizStrings.choicesBehindLifeline
                  : QuizStrings.choicesSpent,
              textAlign: TextAlign.center,
              style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
                fontSize: AppDense.small,
                color: AppColors.creamDim,
              ),
            ),
          ),
        // The choices show when the lifeline bought them, and free on a
        // «صح أم خطأ» item whose two options are already in its text: there is
        // nothing to pay to reveal, and a card with no way to answer is worse
        // than one with the answer on it.
        if (includeChoices && (current.halved || question.optionsAreVerdicts)) ...<Widget>[
          SizedBox(height: compact ? AppSpacing.sm : AppSpacing.md),
          KeyedSubtree(
            key: _choicesAnchor,
            child: GameMotion(
              event: question.id,
              child: _choices(current, compact: compact),
            ),
          ),
        ],
        if (current.hinted) ...<Widget>[
          SizedBox(height: compact ? AppSpacing.sm : AppSpacing.md),
          GameMotion(event: question.id, child: _hintBox(question)),
        ],
      ],
    );
  }

  Widget _categoryChip(QuizCategoryStyle style, String name, {required bool compact}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: style.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: style.accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(style.icon, size: 14, color: style.accent),
          const SizedBox(width: AppSpacing.xs),
          Text(
            name,
            style: AppTypeSnap.of(AppTypography.textTheme.labelMedium)?.copyWith(
              color: AppColors.cream,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _difficultyDots(int tier) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < QuizGame.maxRows; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i <= tier ? AppColors.brass : AppColors.hairline,
              ),
            ),
          ),
      ],
    );
  }

  Widget _pointsPill(QuizCurrent current, {required bool compact}) {
    final int points = game.currentPoints();
    final String suffix = current.halved
        ? QuizStrings.choicesSuffix
        : current.hinted
        ? QuizStrings.hintSuffix
        : '';
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.brass.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.brass.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            QuizStrings.pointsLabel(points),
            style: AppTypeSnap.of(AppTypography.textTheme.labelLarge)?.copyWith(
              color: AppColors.brassSoft,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (suffix.isNotEmpty && !compact)
            Text(
              suffix,
              style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(color: AppColors.creamMuted),
            ),
        ],
      ),
    );
  }

  Widget _whoLine(
    QuizCurrent current,
    QuizTeam team, {
    required bool compact,
    bool inline = false,
  }) {
    if (inline) {
      final bool challenge = current.challengeStep != 0;
      final int answering = challenge ? 1 - current.team : current.team;
      // No «جاوب:» prefix in compact: the team name in its own colour already
      // says who answers, and the header is carrying four things at 320dp.
      return Text(
        game.team(answering).name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        // 12, not 10.5: at 320 this is the one thing in the header that names a
        // person, and at 10.5 it ellipsised to three dots - the chip that read
        // «...» beside the points.
        style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
          color: answering == 0 ? AppColors.brass : AppColors.teal,
          fontWeight: FontWeight.w700,
          fontSize: AppType.caption,
        ),
      );
    }
    final bool challenge = current.challengeStep != 0;
    final int answering = challenge ? 1 - current.team : current.team;
    final Color accent = answering == 0 ? AppColors.brass : AppColors.teal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            if (challenge)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    QuizStrings.challengeBadge,
                    style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            Flexible(child: Text(QuizStrings.answers, style: AppTypeSnap.of(AppTypography.textTheme.bodySmall))),
            // A gap, not a space in the copy: «جواب:» ran straight into the team
            // name and read as one word («جواب:الفريق الأول»).
            const SizedBox(width: AppSpacing.xs),
            Text(
              game.team(answering).name,
              style: AppTypeSnap.of(AppTypography.textTheme.titleMedium)?.copyWith(
                color: accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        if (!challenge)
          Text(
            game.currentPlayer(current.team).isEmpty ? '' : '(${game.currentPlayer(current.team)})',
            style: AppTypeSnap.of(AppTypography.textTheme.labelSmall),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          )
        else if (current.challengeStep == 1)
          Text(QuizStrings.challengeNote, style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)),
      ],
    );
  }

  Widget _prompt(String text, {required bool compact, bool tight = false, int step = 0}) {
    // The question is the thing the family looks at for twenty seconds, so its
    // size comes from the screen rather than from a constant: 28 px was right
    // on a 390-wide phone and a thin line on a 1080-wide one, where the middle
    // of the screen was bare background. The long-question steps stay, because
    // a longer sentence has to fit the same card.
    final Size screen = MediaQuery.sizeOf(context);
    final double base = (screen.shortestSide * 0.065).clamp(20.0, 64.0);
    // And the height steps it up. Width alone meant a 412x915 phone drew the
    // same 26.8 px as a 412x700 one, so the taller the screen the more bare room
    // around a question that never grew into it. Short screens are untouched:
    // the bonus is zero below 700 and the 320 case does not lose a pixel.
    // The question is the only thing on this screen the family is reading, so
    // the height a tall phone has over a short one goes into it, bounded at both
    // ends: a long question never drops below the width-driven base, and a short
    // one never becomes a poster.
    final double taller = ((screen.height - 700) / 14).clamp(0.0, 26.0);
    final double scale = text.length > 140
        ? 0.78
        : text.length > 90
        ? 0.88
        : 1.0;
    // When the options are pinned and the band is short, the stem gives up one
    // step before it gives up its lines: the family reads a smaller question,
    // not a clipped one.
    final double tightScale = tight ? 0.82 : 1.0;
    // One step is a visible step, not a nudge: the point is that the family can
    // read the whole question without scrolling for the end of it.
    final double stepScale = switch (step) {
      0 => 1.0,
      1 => 0.88,
      2 => 0.78,
      _ => 0.70,
    };
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? AppSpacing.xs : AppSpacing.sm),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTypeSnap.of(AppTypography.textTheme.headlineLarge)?.copyWith(
          fontSize: ((base + taller) * tightScale) * scale * stepScale,
          height: compact ? 1.3 : 1.35,
          fontWeight: FontWeight.w800,
          color: AppColors.cream,
        ),
      ),
    );
  }

  /// The question's pictures. The bank stores refs without an extension
  /// (`fl/ae`); `BankPicture` is the one widget that turns a ref into a
  /// picture, from the downloaded content pack first and the bundle second. A
  /// question whose picture is in neither never reaches this screen: the bank is
  /// audited at boot and those questions are dropped.
  ///
  /// The spoken label is generic («صورة السؤال», «صورة 1»), never the bank's
  /// `ialt`: for flags, landmarks and word pictures the alt text is the answer
  /// itself, and the live build makes the same call in `qPics` (23-pictures.js).
  Widget _images(Question question, {required bool compact}) {
    final List<String> operators = question.operators;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          for (int i = 0; i < question.images.length; i++) ...<Widget>[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Text(
                  i - 1 < operators.length ? operators[i - 1] : QuizStrings.chainPlus,
                  style: AppTypeSnap.of(AppTypography.textTheme.headlineMedium)?.copyWith(color: AppColors.brass),
                ),
              ),
            // Flexible, so a two-picture chain shares the card's width on a
            // narrow phone instead of overflowing: the boxes keep their shape
            // and shrink together, and a single picture keeps its full size.
            Flexible(
              child: _imageSlot(
                question.images[i],
                single: question.images.length == 1,
                index: i,
                compact: compact,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// One picture in its own box. The box is the same size for a single picture
  Widget _imageSlot(
    BankImage image, {
    required bool single,
    required int index,
    required bool compact,
  }) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 144, maxHeight: compact ? 72 : double.infinity),
      child: AspectRatio(
        aspectRatio: 144 / 112,
        child: BankPicture(
          image: image,
          semanticLabel: single
              ? QuizStrings.pictureAlt
              : '${QuizStrings.picturePrefix}${index + 1}',
        ),
      ),
    );
  }

  Widget _whoAmIBody(QuizCurrent current, {required bool compact}) {
    final Question question = current.question;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Text(
            '${QuizStrings.whoPrefix} ${(question.prompt ?? '').trim()}',
            textAlign: TextAlign.center,
            style: AppTypeSnap.of(AppTypography.textTheme.headlineMedium)?.copyWith(
              fontSize: AppTypeSize.questionLarge,
              height: 1.4,
              color: AppColors.cream,
            ),
          ),
        ),
        for (int i = 0; i <= current.stage; i++)
          if (i < question.clues.length)
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceRaised.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    QuizStrings.clueLabel(i + 1),
                    style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(color: AppColors.brass),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    question.clues[i],
                    style: AppTypeSnap.of(AppTypography.textTheme.bodyLarge)?.copyWith(
                      color: AppColors.cream,
                      fontSize: AppType.body,
                    ),
                  ),
                ],
              ),
            ),
        Text(
          '${QuizStrings.pointsIfNow} ${arabicDigits('${game.currentPoints()}')}',
          style: AppTypeSnap.of(AppTypography.textTheme.bodySmall),
        ),
      ],
    );
  }

  Widget _choices(QuizCurrent current, {required bool compact, bool tight = false}) {
    final Question question = current.question;
    if (question.choices.isEmpty) {
      return Text(QuizStrings.readChoices, style: AppTypeSnap.of(AppTypography.textTheme.bodyMedium));
    }
    const List<String> alphabet = <String>['أ', 'ب', 'ج', 'د', 'هـ'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < current.optionOrder.length; i++)
          Container(
            // A short phone has to hold four of these plus the reveal row in the
            // band, so the rows themselves give up the padding before anything
            // is allowed to fall off the bottom.
            margin: EdgeInsets.only(bottom: tight ? 2 : (compact ? 3 : AppSpacing.xs)),
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: tight ? 2 : (compact ? 4 : AppSpacing.sm),
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceRaised.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Row(
              children: <Widget>[
                // The letter lives in its own badge: inside the text it was at
                // the mercy of bidi ordering next to the choice.
                Container(
                  width: compact ? 22 : 26,
                  height: compact ? 22 : 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.brass.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.brass.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    i < alphabet.length ? alphabet[i] : arabicDigits('${i + 1}'),
                    style: AppTypeSnap.of(AppTypography.textTheme.labelMedium)?.copyWith(
                      color: AppColors.brassSoft,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    question.choices[current.optionOrder[i]],
                    style: AppTypeSnap.of(AppTypography.textTheme.titleMedium)?.copyWith(
                      color: AppColors.cream,
                      fontSize: AppType.body,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _hintBox(Question question) {
    final String hint = (question.hint ?? '').trim();
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.lightbulb_outline_rounded, size: 18, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              hint.isEmpty ? QuizStrings.giveHint : hint,
              style: AppTypeSnap.of(AppTypography.textTheme.bodyLarge)?.copyWith(color: AppColors.cream),
            ),
          ),
        ],
      ),
    );
  }

  /// «اظهر الإجابة»: a 3-2-1 count, then the sheet. A tap while the count runs
  /// is remembered instead of thrown away, which is the live build's own fix for
  /// a press that silently did nothing.
  Widget _revealRow(bool compact) {
    final int? count = _countdown;
    return Padding(
      padding: EdgeInsets.only(top: compact ? AppSpacing.xs : AppSpacing.sm),
      child: SizedBox(
        // 44, not 40: on a 320 phone this is the biggest control on the screen
        // and it was the one target under the floor. Four pixels, and the row
        // above it has the air to give.
        height: compact ? 44 : 48,
        child: Material(
          color: AppColors.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: _reveal,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.hairlineStrong),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    count == null ? Icons.lock_open_rounded : Icons.timer_outlined,
                    size: 18,
                    color: AppColors.brass,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    count == null ? QuizStrings.revealAnswer : arabicDigits('$count'),
                    style: AppTypeSnap.of(AppTypography.textTheme.titleMedium)?.copyWith(
                      color: AppColors.cream,
                      fontWeight: FontWeight.w800,
                      fontSize: count == null ? AppType.body : AppType.question,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The answer, as the hero of its panel.
  ///
  /// The panel takes a share of the band it sits in, and the answer is set
  /// large and centred inside it. Before this the panel was a strip with the
  /// answer at 19 px, and the air that followed it read as leftover rather
  /// than as air: a filled bar is the strongest "content ends here" mark on a
  /// screen. Growing the panel and giving the height to the answer uses the
  /// space instead of hiding it behind a surface.
  /// The steal, as a surface under the question.
  ///
  /// The challenge state hides the lifelines and has no reveal row, so the
  /// question floated in 400 px of air with only the verdict bar under it. This
  /// is the content that space was missing: who is answering, and what it is
  /// worth, as a value rather than a sentence.
  Widget _stealPanel(QuizCurrent current, {required bool compact, required double minHeight}) {
    final bool roomy = MediaQuery.sizeOf(context).width >= 380;
    final String answering = game.team(1 - current.team).name;
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        roomy ? AppSpacing.sm : 6,
        AppSpacing.md,
        roomy ? AppSpacing.sm : 6,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            AppColors.warning.withValues(alpha: 0.18),
            AppColors.surfaceRaised,
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '${QuizStrings.answers} $answering',
            style: AppTypeSnap.of(AppTypography.textTheme.titleMedium)?.copyWith(
              color: AppColors.cream,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: roomy ? AppSpacing.xs : 2),
          Text(
            '+${arabicDigits('${current.challengePoints}')}',
            style: AppTypeSnap.of(AppTypography.textTheme.displayMedium)?.copyWith(
              fontFamily: AppFonts.body,
              fontFamilyFallback: AppFonts.fallback,
              fontSize: roomy ? AppType.display : AppType.question,
              height: AppType.heightOf(roomy ? AppType.display : AppType.question),
              color: AppColors.warning,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: roomy ? AppSpacing.xs : 2),
          Text(
            '${QuizStrings.challengeStake} · ${QuizStrings.challengeSafe}',
            textAlign: TextAlign.center,
            style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
              fontSize: AppDense.small,
              color: AppColors.creamDim,
            ),
          ),
        ],
      ),
    );
  }

  Widget _answerSheet(QuizCurrent current, {required double minHeight}) {
    final Question question = current.question;
    final String explanation = (question.explanation ?? '').trim();
    final bool roomy = MediaQuery.sizeOf(context).width >= 380;
    return Container(
      // No max height: a sentence-long answer wraps to three lines at 24 on a
      // 320 phone, and a cap here clipped it to one.
      constraints: BoxConstraints(minHeight: minHeight),
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        roomy ? AppSpacing.sm : 6,
        AppSpacing.sm,
        roomy ? AppSpacing.sm : 6,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppColors.tealDeep, AppColors.surfaceRaised],
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.5)),
      ),
      child: Stack(
        children: <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(0, roomy ? 24 : 14, 0, roomy ? 24 : 14),
            child: Center(
              child: Text(
                '${QuizStrings.answerPrefix}${question.answer}',
                textAlign: TextAlign.center,
                // The six-rung ladder, not the dense scale: this screen has the
                // room, and the answer is the one thing on it to read from the
                // far side of a table.
                style: AppTypeSnap.of(AppTypography.textTheme.displayMedium)?.copyWith(
                  fontFamily: AppFonts.body,
                  fontFamilyFallback: AppFonts.fallback,
                  // 40 on a tall phone, 24 on a short one. At 32 the panel was
                  // mostly empty green with a word in it: the space was painted
                  // rather than used. 40 is the display rung and it holds a
                  // sentence at 412; a short phone keeps 24 because the band
                  // there is 241 px and the card has to stay inside it.
                  fontSize: roomy ? AppType.display : AppType.question,
                  height: AppType.heightOf(roomy ? AppType.display : AppType.question),
                  color: AppColors.cream,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: -8,
            start: -8,
            child: IconButton(
              onPressed: game.hideAnswer,
              iconSize: 18,
              // 40x40 with 34x32 of ink was under the floor: the one control
              // on the reveal that a thumb has to find on a phone held by a
              // child. Compact density was what shrank it.
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsets.zero,
              tooltip: QuizStrings.lfUsed,
              icon: const Icon(Icons.close_rounded, color: AppColors.creamMuted),
            ),
          ),
          if (explanation.isNotEmpty)
            PositionedDirectional(
              bottom: 0,
              start: 0,
              end: 0,
              child: Text(
                explanation,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypeSnap.of(AppTypography.textTheme.bodyMedium)?.copyWith(
                  fontSize: AppType.body,
                  color: AppColors.creamDim,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _verdictRow(QuizCurrent current, bool compact) {
    if (current.challengeStep == 1) {
      final String other = game.team(1 - current.team).name;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _button(
            label:
                '${QuizStrings.challengeTeamName(other)} '
                '+${arabicDigits('${current.challengePoints}')}',
            color: AppColors.warning,
            compact: compact,
            onTap: () => game.startChallenge(),
          ),
          const SizedBox(height: AppSpacing.sm),
          _button(
            label: QuizStrings.noChallenge,
            color: AppColors.surfaceHigh,
            compact: compact,
            onTap: () => game.skipChallenge(),
          ),
        ],
      );
    }
    final bool who = current.question.format == QuestionFormat.whoAmI;
    final bool nextClue = who && current.stage < 2;
    return Row(
      children: <Widget>[
        Expanded(
          child: _button(
            label: QuizStrings.rightPoints(
              current.challengeStep == 2 ? current.challengePoints : game.currentPoints(),
            ),
            color: AppColors.success,
            compact: compact,
            onTap: () {
              unawaited(SoundService.instance.play(SoundCue.correct));
              if (game.current?.challengeStep == 2) {
                game.challengeRight();
              } else {
                game.award();
              }
            },
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _button(
            label: '${QuizStrings.wrong}${nextClue ? QuizStrings.nextClueSuffix : ''}',
            color: AppColors.danger,
            compact: compact,
            onTap: () {
              unawaited(SoundService.instance.play(SoundCue.wrong));
              // A reveal count that is still running must not land on the next
              // state: it would show the answer to the team that is stealing.
              _beat?.cancel();
              setState(() {
                _countdown = null;
                _queued = false;
              });
              if (game.current?.challengeStep == 2) {
                game.challengeWrong();
              } else {
                game.wrong();
              }
            },
          ),
        ),
      ],
    );
  }

  /// A verdict pad: a slab of the same fired clay as the board, with the
  /// verdict carried by its rim and its word, not by a saturated fill.
  ///
  /// The old pads were 90%-opaque success green and danger red with black text:
  /// two traffic lights under a warm room, and the loudest thing on a screen
  /// whose subject is the question. Now the pad is dark, the rim and the label
  /// carry the meaning, and it is taller than it was, because a host thumb
  /// marks the answer on a tablet held in one hand.
  Widget _button({
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool compact = false,
  }) {
    final bool neutral = color == AppColors.surfaceHigh;
    final Color ink = neutral ? AppColors.cream : color;
    // The verdict buttons take a share of a tall phone's height: they are the
    // two things a thumb reaches for in a hurry, and 76 was leaving 339 px of
    // nothing elsewhere on a 915-tall screen.
    final bool tall = MediaQuery.sizeOf(context).height > 700;
    return SizedBox(
      height: compact ? 64 : (tall ? 88 : 76),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[AppColors.surfaceHigh, AppColors.surfaceRaised],
          ),
          border: Border.all(
            color: neutral ? AppColors.hairlineStrong : color.withValues(alpha: 0.75),
            width: 1.6,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: color.withValues(alpha: neutral ? 0.0 : 0.14),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onTap,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppTypeSnap.of(AppTypography.textTheme.titleLarge)?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w800,
                      fontSize: AppType.sectionHeader,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _askChoices() async {
    final QuizCurrent? current = game.current;
    if (current == null || !game.choicesAllowed || current.halved) {
      return;
    }
    if (game.team(current.team).choicesLeft < 1) {
      widget.onToast(QuizStrings.lfUsed);
      return;
    }
    final bool? ok = await _confirm(
      QuizStrings.useChoicesTitle,
      QuizStrings.useChoicesMsg,
      game.currentPoints(),
      game.currentPoints() ~/ 2,
    );
    if (ok == true && game.useChoices()) {
      widget.onToast(QuizStrings.toastChoices);
    }
  }

  Future<void> _askHint() async {
    final QuizCurrent? current = game.current;
    if (current == null || !game.hintAllowed || current.hinted) {
      return;
    }
    if (game.team(current.team).hintLeft < 1) {
      widget.onToast(QuizStrings.lfUsed);
      return;
    }
    // The second gate, and it stays: `hintAllowed` already carries the row's
    // hint text, so the chip cannot reach this branch, but the deduction below
    // must never depend on a chip's state to be safe. Same reason `useHint()`
    // keeps its own check.
    if (!game.hasHintText) {
      widget.onToast(QuizStrings.noHint);
      return;
    }
    final bool? ok = await _confirm(
      QuizStrings.useHintTitle,
      QuizStrings.useHintMsg,
      game.currentPoints(),
      (game.currentPoints() - 5).clamp(0, 999),
    );
    if (ok == true && game.useHint()) {
      widget.onToast(QuizStrings.toastHint);
    }
  }

  /// «غيّر السؤال» was the one lifeline that spent itself on a single tap. A
  /// tap on a tablet passed round a family is not a decision; it is a brush.
  Future<void> _askChange() async {
    if (!game.canChange()) {
      return;
    }
    final bool? ok = await _confirmPlain(QuizStrings.useChangeTitle, QuizStrings.useChangeMsg);
    if (ok == true && game.beginChange()) {
      widget.onToast(QuizStrings.toastChanged);
    }
  }

  /// The confirmation for a lifeline that costs no points: the same two
  /// buttons, without the from → to row that would read «١٠ ← ١٠».
  Future<bool?> _confirmPlain(String title, String body) {
    // The clock stops while the dialog is up: see QuizGame.underCover.
    final Future<bool?> asked = showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceRaised,
          title: Text(title, style: AppTypeSnap.of(AppTypography.textTheme.titleLarge)),
          content: Text(body, style: AppTypeSnap.of(AppTypography.textTheme.bodyMedium)),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(QuizStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(QuizStrings.confirmUse),
            ),
          ],
        );
      },
    );
    return game.underCover<bool>(() => asked);
  }

  /// Shown while the question on screen is worth nothing: both lifelines have
  /// been spent, so a correct answer marks the cell and adds zero.
  Widget _zeroPointsNotice() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
        child: Row(
          children: <Widget>[
            const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.warning),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                QuizStrings.zeroPointsNote,
                maxLines: 2,
                style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)?.copyWith(
                  fontSize: AppType.caption,
                  color: AppColors.warning,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool?> _confirm(String title, String body, int from, int to) {
    final Future<bool?> asked = showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceRaised,
          title: Text(title, style: AppTypeSnap.of(AppTypography.textTheme.titleLarge)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(body, style: AppTypeSnap.of(AppTypography.textTheme.bodyMedium)),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    arabicDigits('$from'),
                    style: AppTypeSnap.of(AppTypography.textTheme.headlineMedium)?.copyWith(
                      color: AppColors.creamMuted,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                    child: Icon(Icons.arrow_back_rounded, size: 16, color: AppColors.creamMuted),
                  ),
                  Text(
                    arabicDigits('$to'),
                    style: AppTypeSnap.of(AppTypography.textTheme.headlineMedium)?.copyWith(color: AppColors.brass),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(QuizStrings.pointWord, style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(QuizStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(QuizStrings.confirmUse),
            ),
          ],
        );
      },
    );
    return game.underCover<bool>(() => asked);
  }
}
