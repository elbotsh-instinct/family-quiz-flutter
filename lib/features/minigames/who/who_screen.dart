
import 'dart:async';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:family_quiz/features/minigames/winner_reporter.dart';
import 'package:material_ui/material_ui.dart';

class WhoScreen extends StatefulWidget {
  const WhoScreen({super.key, required this.onExit,
    this.onWinner, this.game});

  /// Back to the mini-games menu.
  final VoidCallback onExit;

  /// Who won, when this game can say. The evening commits it on exit, so a
  /// family that walks away still gets the round counted, once.
  final ValueChanged<int?>? onWinner;

  /// A game handed in by a test, so a golden can be captured in a chosen state.
  /// The screen disposes only the game it built itself: a game handed in belongs
  /// to whoever handed it in, and a test that pumps the screen twice would
  /// otherwise be using a disposed game on the second pump.
  final WhoGame? game;

  @override
  State<WhoScreen> createState() => _WhoScreenState();
}

class _WhoScreenState extends State<WhoScreen> with WinnerReporter<WhoScreen> {
  @override
  ValueChanged<int?>? get winnerCallback => widget.onWinner;

  /// This game's corner and its own colour, from the theme it is already inside.
  /// The olive accent measures 8.23 / 7.62 / 7.06 against the three surfaces this
  /// screen draws on, so it carries text as well as frames.
  /// This screen's theme. Read from `kMiniThemes` by the id this screen hands to
  /// `MiniIntroReplay`, which is the same theme that widget installs in the
  /// scope: a `MiniThemeScope.maybeOf(context)` on this State would look ABOVE
  /// that scope and always return null, which is how the first version of this
  /// change silently painted brass and still moved the goldens (every radius
  /// collapsed to the fallback).
  MiniTheme get _theme => kMiniThemes['who']!;
  double get _corner => _theme.shapes.radius;
  Color get _accent => _theme.accent;
  WhoGame? _game;
  GameTimer? _clock;
  int _left = 60;

  /// False until the two team names are in, so a turn never starts on a default
  /// nobody chose.
  bool _started = false;

  /// The explanation runs before the clock does, and again on request.
  bool _intro = false;

  List<String> _names = <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_game != null) {
      return;
    }
    final WhoGame? handed = widget.game;
    if (handed != null) {
      _game = handed;
      _started = true;
      _left = handed.seconds;
      unawaited(SoundService.instance.prepare());
      return;
    }
    _game = WhoGame(teams: _names);
    _left = _game!.seconds;
    unawaited(SoundService.instance.prepare());
  }

  @override
  void dispose() {
    _clock?.cancel();
    // Only the game this screen built. A game handed in belongs to the caller.
    if (widget.game == null) {
      _game?.dispose();
    }
    super.dispose();
  }

  void _start(String one, String two) {
    setState(() {
      _names = <String>[one, two];
      _game?.dispose();
      _game = WhoGame(teams: _names);
      _left = _game!.seconds;
      _started = true;
      // The explanation opens the game, the way it does in the other six. A
      // family meeting a game for the first time should not have to find it, and
      // this screen used to open straight into the names with no intro at all.
      _intro = true;
    });
  }

  void _introDone() {
    setState(() {
      _intro = false;
    });
  }

  void _runClock() {
    _clock?.cancel();
    _clock = GameTimer.periodic(const Duration(seconds: 1), (GameTimer timer) {
      final WhoGame? game = _game;
      if (game == null || !mounted || game.phase != WhoPhase.play) {
        timer.cancel();
        return;
      }
      if (_left > 1) {
        setState(() => _left--);
        MiniSound.fire(MiniCue.whoTick);
        return;
      }
      timer.cancel();
      setState(() => _left = 0);
      game.timeUp();
      unawaited(SoundService.instance.play(SoundCue.wrong));
    });
  }

  /// The rules are read: the tablet goes to the first team, and the word stays
  /// hidden until they say they are ready.
  void _handOver() {
    final WhoGame? game = _game;
    if (game == null) {
      return;
    }
    game.startTurn();
    MiniSound.fire(MiniCue.whoPass);
  }

  /// The explainer is holding the tablet: the clock starts and the first word
  /// is drawn.
  void _startTurn() {
    final WhoGame? game = _game;
    if (game == null) {
      return;
    }
    game.beginTurn();
    unawaited(SoundService.instance.play(SoundCue.tap));
    _runClock();
  }

  void _gotIt() {
    final WhoGame? game = _game;
    if (game == null) {
      return;
    }
    game.gotIt();
    MiniSound.fire(MiniCue.whoCorrect);
  }

  void _skip() {
    final WhoGame? game = _game;
    if (game == null) {
      return;
    }
    game.skip();
    unawaited(SoundService.instance.play(SoundCue.tap));
  }

  void _nextTurn() {
    final WhoGame? game = _game;
    if (game == null) {
      return;
    }
    _clock?.cancel();
    _clock = null;
    setState(() => _left = game.seconds);
    game.nextTurn();
    if (game.phase == WhoPhase.finished) {
      MiniSound.fire(MiniCue.gameWin);
    }
  }

  @override
  Widget build(BuildContext context) {
    final MiniIdentity identity = kMiniIdentities['who']!;
    return MiniIntroReplay(
      identity: identity,
      visible: _game == null || _game!.phase != WhoPhase.play,
      onReplay: () => setState(() {
        _intro = true;
      }),
      // The board arrives: no scene in front of the play screen, its own pieces
      // taking their places.
      child: MiniEntrance(
        gameId: 'who',
        enabled: _intro,
        onDone: _introDone,
        child: _buildInner(context),
      ),
    );
  }

  /// The screen itself: the names, the ready state and the round.
  Widget _buildInner(BuildContext context) {
    if (!_started) {
      return DuelNames(
        onStart: _start,
        one: _names[0],
        two: _names[1],
        labelOne: MinigamesStrings.teamLabelOne,
        labelTwo: MinigamesStrings.teamLabelTwo,
        defaultOne: MinigamesStrings.teamOne,
        defaultTwo: MinigamesStrings.teamTwo,
        hint: MinigamesStrings.whoDesc,
      );
    }
    final WhoGame? game = _game;
    if (game == null) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: game,
      builder: (BuildContext context, Widget? child) {
        reportOutcome(finished: game.phase == WhoPhase.finished, seat: game.winner);
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.sm,
            AppSpacing.gutter,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    MinigamesStrings.whoTurn(game.teams[game.turn]),
                    style: AppTypography.textTheme.titleMedium?.copyWith(color: _accent),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  // Both counts, always. The game is a comparison, and a team that
                  // cannot see the other team's count cannot pace itself.
                  Row(
                    children: <Widget>[
                      for (int i = 0; i < game.teams.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: AppSpacing.sm),
                        Expanded(child: _scoreChip(game, i)),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(child: MiniEnterItem(index: 1, child: _middle(game))),
              // A clear gap: the clock ring used to sit on the top edge of the
              // «جابها» button, so the two read as one crowded block.
              const SizedBox(height: AppSpacing.xl),
              MiniEnterItem(index: 2, lift: 0.7, child: _footer(game)),
            ],
          ),
        );
      },
    );
  }

  /// The rules plate: the paragraph and the two scoring rows, unchanged, in a
  /// plate that opens from «القواعد» and closes with the sheet.
  void _showRules() {
    final WhoGame? game = _game;
    if (game == null) {
      return;
    }
    unawaited(SoundService.instance.play(SoundCue.tap));
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: _rulesPlate(game)),
        ),
      ),
    );
  }

  Widget _rulesPlate(WhoGame game) {
    return MiniPlate(
      label: MinigamesStrings.chainReadyLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            MinigamesStrings.whoRules(game.seconds),
            style: AppTypography.textTheme.bodyLarge?.copyWith(
              fontSize: AppTypeSize.reading,
              color: AppColors.cream,
              height: 1.55,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _ruleRow(MinigamesStrings.whoGotIt, MinigamesStrings.whoGotItRule),
          const SizedBox(height: AppSpacing.sm),
          _ruleRow(MinigamesStrings.whoSkip, MinigamesStrings.whoSkipRule),
        ],
      ),
    );
  }

  Widget _middle(WhoGame game) {
    switch (game.phase) {
      case WhoPhase.ready:
        // The rules the table has to agree on before the clock starts, in one
        // card that is the size of its own words. The card used to fill the
        // middle of the phone and spread three blocks down it, which left two
        // dead bands inside a card that had nothing to put in them.
        // The paragraph and the two scoring rows moved behind «القواعد», the way
        // «السلسلة» and «أتوبيس» do it. What stays is his own one-line description,
        // which already carries the game's constraint - explain the word without
        // saying it - so the rule a team can lose by not knowing is the first line
        // on the screen, not the fourth.
        return Center(
          child: MiniPlate(
            label: MinigamesStrings.chainReadyLabel,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  MinigamesStrings.whoDesc,
                  style: AppTypography.textTheme.bodyLarge?.copyWith(
                    fontSize: AppTypeSize.reading,
                    color: AppColors.cream,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  MinigamesStrings.rulesPointer,
                  style: AppTypography.textTheme.bodySmall?.copyWith(color: AppColors.creamDim),
                ),
                const SizedBox(height: AppSpacing.md),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: _showRules,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                      minimumSize: const Size(44, 40),
                    ),
                    child: const Text(MinigamesStrings.turnRulesButton),
                  ),
                ),
              ],
            ),
          ),
        );
      case WhoPhase.handoff:
        // The privacy gate. The word is already dealt and none of it is drawn
        // here: this screen exists so the team that guesses never sees it.
        return Center(
          child: MiniPlate(
            label: MinigamesStrings.whoHandoffLabel,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  game.teams[game.turn],
                  textAlign: TextAlign.center,
                  style: AppTypography.textTheme.displayMedium?.copyWith(color: _accent),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  MinigamesStrings.whoHandoffLine,
                  textAlign: TextAlign.center,
                  style: AppTypography.textTheme.bodyLarge?.copyWith(
                    fontSize: AppTypeSize.reading,
                    color: AppColors.cream,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
        );
      case WhoPhase.play:
        // The word is the game: it fills the plate, and the clock and the count
        // sit under it as one group.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: MiniPlate(
                fill: true,
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    // The word is the game, so it is sized to the plate it is
                    // given: a fixed 120 in a plate the height of the phone left a
                    // third of the plate as its own background.
                    final TextStyle style = AppTypography.textTheme.displayLarge!;
                    final double size = fitSizeForBlock(
                      game.current,
                      style,
                      constraints.maxWidth,
                      constraints.maxHeight,
                      min: AppTypeSize.statement,
                      max: AppTypeSize.countdown * 1.8,
                    );
                    return Center(
                      child: Text(
                        game.current,
                        textAlign: TextAlign.center,
                        style: style.copyWith(fontSize: size, color: _accent),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                MiniClock(left: _left, total: game.seconds, size: 116),
                const SizedBox(width: AppSpacing.lg),
                MiniChain(count: game.got[game.turn]),
              ],
            ),
          ],
        );
      case WhoPhase.summary:
        // One fact, said once, in a card the size of the three lines that say it:
        // whose turn ended, the count, and what was counted. The count was sized
        // to the plate before, and a numeral drawn to the plate's height spilled
        // out of the card and was cut off at the screen edge.
        return Center(
          child: MiniPlate(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  MinigamesStrings.whoTimeUp(game.teams[game.turn]),
                  textAlign: TextAlign.center,
                  style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.creamDim),
                ),
                const SizedBox(height: AppSpacing.md),
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final TextStyle style = AppTypography.textTheme.displayLarge!;
                    // The card's width, less a margin on each side: the numeral
                    // sits inside the card, never on its edge.
                    final double size = fitSizeForBlock(
                      arNum(game.got[game.turn]),
                      style,
                      constraints.maxWidth - AppSpacing.xxl,
                      AppTypeSize.scoreBoard * 0.8,
                      min: AppTypeSize.clock,
                      max: AppTypeSize.scoreBoard,
                    );
                    return Text(
                      arNum(game.got[game.turn]),
                      textAlign: TextAlign.center,
                      style: style.copyWith(fontSize: size, height: 1, color: _accent),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  MinigamesStrings.whoOneWord,
                  textAlign: TextAlign.center,
                  style: AppTypography.textTheme.titleMedium?.copyWith(color: _accent),
                ),
              ],
            ),
          ),
        );
      case WhoPhase.finished:
        return Center(child: _finishCard(game));
    }
  }

  Widget _footer(WhoGame game) {
    switch (game.phase) {
      case WhoPhase.ready:
        return MiniAction(label: MinigamesStrings.whoHandOver, onTap: _handOver, primary: true);
      case WhoPhase.handoff:
        return MiniAction(label: MinigamesStrings.whoReady, onTap: _startTurn, primary: true);
      case WhoPhase.play:
        return Row(
          children: <Widget>[
            Expanded(
              flex: 2,
              child: MiniAction(label: MinigamesStrings.whoGotIt, onTap: _gotIt, primary: true),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: MiniAction(label: MinigamesStrings.whoSkip, onTap: _skip),
            ),
          ],
        );
      case WhoPhase.summary:
        // The last turn's button is the result, not another turn: a table that
        // reads «دور الفريق التاني» after the second team is done waits for a
        // turn that never comes.
        return MiniAction(
          label: game.turn == 0 ? MinigamesStrings.whoNextTeam : MinigamesStrings.whoFinish,
          onTap: _nextTurn,
          primary: true,
        );
      case WhoPhase.finished:
        return Row(
          children: <Widget>[
            Expanded(
              child: MiniAction(
                label: MinigamesStrings.roadAgain,
                onTap: () => _start(_names[0], _names[1]),
                primary: true,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: MiniAction(label: MinigamesStrings.backToMenu, onTap: widget.onExit),
            ),
          ],
        );
    }
  }

  /// One team's count as a chip that also names the team, lit for the team on
  /// turn. Two of them are the whole scoreboard.
  Widget _scoreChip(WhoGame game, int team) {
    final bool onTurn = game.turn == team;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: onTurn ? _accent.withValues(alpha: 0.14) : AppColors.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(_corner),
        border: Border.all(color: onTurn ? _accent : AppColors.hairlineStrong),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              game.teams[team],
              overflow: TextOverflow.ellipsis,
              style: AppTypography.textTheme.labelMedium?.copyWith(
                color: onTurn ? _accent : AppColors.creamDim,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          // A zero in Arabic-Indic is a dot, and at this size a dot reads as a
          // full stop: the team with nothing scored looked like the team whose
          // count had gone missing. The digit stays the digit, drawn larger and
          // at full ink so it reads as a numeral rather than punctuation.
          Text(
            arNum(game.got[team]),
            style: AppTypography.textTheme.titleMedium?.copyWith(
              color: game.got[team] == 0
                  ? AppColors.cream
                  : (onTurn ? _accent : AppColors.creamMuted),
              fontSize: game.got[team] == 0
                  ? (AppTypography.textTheme.titleMedium?.fontSize ?? 16) * 1.4
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _finishCard(WhoGame game) {
    final int? winner = game.winner;
    return MiniPlate(
      label: MinigamesStrings.whoFinish,
      fill: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < game.teams.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      game.teams[i],
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.textTheme.titleLarge?.copyWith(
                        color: winner == i ? _accent : AppColors.creamDim,
                      ),
                    ),
                  ),
                  Text(
                    arNum(game.got[i]),
                    style: AppTypography.textTheme.headlineMedium?.copyWith(
                      color: winner == i ? _accent : AppColors.creamMuted,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            winner == null
                ? MinigamesStrings.tfDraw
                : MinigamesStrings.tfWinner(game.teams[winner]),
            textAlign: TextAlign.center,
            style: AppTypography.textTheme.titleMedium?.copyWith(color: _accent),
          ),
        ],
      ),
    );
  }

  /// A rule as the button that does it, then what it does. The labels are the
  /// ones on the buttons the team will press, so the rule reads as the action.
  Widget _ruleRow(String label, String meaning) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
          decoration: BoxDecoration(
            color: _accent.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(_corner),
            border: Border.all(color: _accent),
          ),
          child: Text(
            label,
            style: AppTypography.textTheme.titleMedium?.copyWith(
              fontSize: AppTypeSize.button,
              color: _accent,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            meaning,
            style: AppTypography.textTheme.bodyMedium?.copyWith(
              fontSize: AppTypeSize.points,
              color: AppColors.creamDim,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
