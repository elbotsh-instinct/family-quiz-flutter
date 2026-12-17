import 'dart:async';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/performance/frame_stats.dart';
import 'package:family_quiz/core/settings/settings_scope.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/time/game_timer.dart';
import 'package:family_quiz/core/widgets/mode_explain_page.dart';
import 'package:family_quiz/core/widgets/victory_burst.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_result_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_setup_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_exit_guard.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_explain_stage.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_intro.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_player.dart';
import 'package:material_ui/material_ui.dart';

/// الطور الأساسي: لوحة تصنيفات، صعوبة ١٠/٢٠/٣٠، نقاط، ووسائل مساعدة.
/// A port of the board the family already plays on the web build
/// (`elbotsh-instinct/family-quiz-bank`), rebuilt with Flutter widgets: same
/// categories x difficulty board, same question card variants, same lifelines,
/// same turn logic and same scoring. The host supplies the top bar, the
/// background and the back button; this mode returns content only.
class QuizMode extends GameMode {
  const QuizMode({this.resume});

  /// A saved night to put back on the board instead of starting on setup.
  /// Null is the ordinary case: a new game.
  final QuizSnapshot? resume;

  @override
  String get id => 'quiz';

  @override
  String get title => 'كويز العيلة';

  @override
  String get subtitle => 'التصنيفات والصعوبة والنقاط';

  @override
  String get description =>
      'اللعبة الأصلية: تصنيفات، سؤال ورا سؤال، ونقاط على حسب الصعوبة، '
      'مع وسائل المساعدة.';

  @override
  IconData get icon => Icons.grid_view_rounded;

  @override
  ModeAccent get accent => ModeAccent.brass;

  @override
  String? get explainerClip => 'quiz';

  @override
  String? get explainerScript => QuizStrings.explainer;

  @override
  ModeExplainStage? get explainerStage => quizExplainStage;

  @override
  Widget build(BuildContext context) {
    return QuizRoot(resume: resume);
  }
}

/// Owns the game, the one-second clock and the small messages, and shows the
/// screen for the current phase.
class QuizRoot extends StatefulWidget {
  const QuizRoot({super.key, this.resume});

  /// The night to restore when the game is created. Null starts on setup.
  final QuizSnapshot? resume;

  @override
  State<QuizRoot> createState() => _QuizRootState();
}

class _QuizRootState extends State<QuizRoot> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) _rememberNight(force: true);
  }

  QuizGame? _game;
  GameTimer? _clock;
  String? _toast;

  /// Where the night is kept so it can be picked up again. Writes are driven by
  /// the log, not by every notification: the clock notifies once a second and a
  /// file write a second would be absurd.
  final QuizResumeStore _resumeStore = QuizResumeStore();
  int _savedLogLength = -1;

  /// Whether tonight's launch intro has played. Reset when the family is back
  /// on setup, so every new game gets its own intro and no second one plays
  /// over a board that is already running.
  bool _introPlayed = false;
  QuizPhase? _lastPhase;

  /// True while the intro route is on the navigator, so a rebuild cannot push
  /// a second one on top of the first.
  bool _introRouteOpen = false;

  GameTimer? _toastTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_game != null) {
      return;
    }
    final QuestionBank? bank = AppScope.of(context).bank;
    if (bank == null) {
      return;
    }
    _game = QuizGame(bank: bank);
    final QuizSnapshot? resume = widget.resume;
    if (resume != null) {
      _introPlayed = _game!.restore(resume);
      _savedLogLength = _game!.log.length;
      if (!_introPlayed) {
        // The card offered a night this build cannot open. Landing the family on
        // a fresh board with no word about the night they left is the same
        // silence as losing it, so say it once, after the first frame.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _showToast(QuizStrings.resumeGoneToast);
          }
        });
      }
    }
    _game!.addListener(_onGameChanged);
    _syncClock();
  }

  QuizCurrent? _timedQuestion;
  int? _revision;

  void _syncClock() {
    final QuizGame? game = _game;
    final QuizCurrent? question = game?.phase == QuizPhase.question ? game?.current : null;
    final QuizCurrent? running = question?.timerRunning == true ? question : null;
    if (identical(running, _timedQuestion) && running?.timerRevision == _revision) {
      return;
    }
    _revision = running?.timerRevision;
    _clock?.cancel();
    _timedQuestion = running;
    _clock = running == null
        ? null
        : GameTimer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rememberNight(force: true);
    _clock?.cancel();
    _toastTimer?.cancel();
    _game?.removeListener(_onGameChanged);
    _game?.dispose();
    super.dispose();
  }

  void _onGameChanged() {
    _syncClock();
    if (_game?.phase == QuizPhase.setup) _introPlayed = false;
    final QuizPhase? phase = _game?.phase;
    // The frame meter labels frames by what was on screen, and inside this mode
    // the screen is the phase. Reported from the listener that already runs on
    // every structural change: no new listener, no allocation, nothing about
    // the game moves.
    FrameStats.instance.setScreen(switch (phase) {
      null => FrameLabel.unknown,
      QuizPhase.setup => FrameLabel.quizSetup,
      QuizPhase.board => FrameLabel.quizBoard,
      QuizPhase.question => FrameLabel.quizQuestion,
      QuizPhase.result => FrameLabel.quizResult,
    });
    if (phase == QuizPhase.result && _lastPhase != QuizPhase.result) {
      // The night is over: one win cue, on the edge into the result screen.
      unawaited(SoundService.instance.play(SoundCue.win));
    }
    _lastPhase = phase;
    // A tick of the clock is not a reason to rebuild the world. The engine
    // notifies once a second while a question runs, and answering that with a
    // whole-subtree setState rebuilt 197 elements a second - measured, not
    // guessed - for a number that only the ring and its digits read. The ring
    // listens to the game itself now, so the root only rebuilds when something
    // structural moved.
    final String key = _structureKey();
    if (mounted && key != _lastStructureKey) {
      _lastStructureKey = key;
      setState(() {});
    }
    _rememberNight();
  }

  String _lastStructureKey = '';

  /// Everything the tree is built from, minus the clock. Two states with the
  /// same key draw the same screen.
  String _structureKey() {
    final QuizGame? game = _game;
    if (game == null) {
      return '';
    }
    final QuizCurrent? c = game.current;
    return <Object?>[
      game.phase,
      game.turn,
      game.changing,
      game.teams.map((QuizTeam t) => '${t.score}/${t.choicesLeft}/${t.changeLeft}/${t.hintLeft}').join(','),
      game.log.length,
      c?.question.id,
      c?.challengeStep,
      c?.challengePoints,
      c?.answerVisible,
      c?.halved,
      c?.hinted,
      c?.stage,
      c?.timeUp,
      c?.team,
    ].join('|');
  }

  /// Save interactions immediately and checkpoint the countdown every five seconds.
  Object? _checkpoint;

  void _rememberNight({bool force = false}) {
    final QuizGame? game = _game;
    if (game == null) {
      return;
    }
    if (game.phase == QuizPhase.result) {
      if (_savedLogLength >= 0) {
        _checkpoint = null;
        _savedLogLength = -1;
        unawaited(_resumeStore.clear());
      }
      return;
    }
    if (game.phase != QuizPhase.board && game.phase != QuizPhase.question) {
      return;
    }
    final QuizCurrent? c = game.current;
    final Object checkpoint = (
      game.questionsPlayed,
      game.turn,
      game.phase,
      c?.question.id,
      c?.stage,
      c?.answerVisible,
      c?.halved,
      c?.hinted,
      c?.challengeStep,
      c?.timerRunning,
      c?.timerRevision,
      c == null ? null : c.secondsLeft ~/ 5,
    );
    if (!force && checkpoint == _checkpoint) return;
    _checkpoint = checkpoint;
    _savedLogLength = game.questionsPlayed;
    unawaited(_resumeStore.write(game.snapshot()));
  }

  /// The clock only runs while a question is on screen and its timer is running.
  void _tick() {
    final QuizGame? game = _game;
    if (game == null || game.phase != QuizPhase.question) {
      return;
    }
    if (game.current?.timerRunning ?? false) {
      game.tickDown();
      // Only the last three seconds: a tick every second for a minute is a
      // clock that grates, and the point of the cue is the pressure at the end.
      final int left = game.current?.secondsLeft ?? 0;
      if (left == 0) {
        unawaited(SoundService.instance.play(SoundCue.timeout));
      } else if (left <= 3) {
        unawaited(SoundService.instance.play(SoundCue.tick));
      }
    }
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = GameTimer(const Duration(milliseconds: 2400), () {
      if (mounted) {
        setState(() => _toast = null);
      }
    });
  }

  Future<void> _explainLifeline(int index) {
    const List<String> titles = <String>[
      QuizStrings.lfChoices,
      QuizStrings.lfChange,
      QuizStrings.lfHint,
    ];
    const List<String> bodies = <String>[
      QuizStrings.lfChoiceDesc,
      QuizStrings.lfChangeDesc,
      QuizStrings.lfHintDesc,
    ];
    final QuizGame? game = _game;
    // Held as a future rather than wrapped inline, so the dialog body below is
    // untouched by this change: the clock is held for as long as it is up, and
    // the body stays readable.
    final Future<void> shown = showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceRaised,
          title: Text(titles[index], style: AppTypography.textTheme.titleLarge),
          content: Text(bodies[index], style: AppTypography.textTheme.bodyMedium),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(QuizStrings.ok),
            ),
          ],
        );
      },
    );
    return game == null ? shown : game.underCover<void>(() => shown);
  }

  @override
  Widget build(BuildContext context) {
    final QuizGame? game = _game;
    if (game == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            'مفيش بنك أسئلة محمّل، فمفيش لوحة.',
            textAlign: TextAlign.center,
            style: AppTypography.textTheme.bodyMedium,
          ),
        ),
      );
    }

    // The intro is the one moment in the app where nothing else competes, so it
    // goes on its own opaque route above the mode's chrome rather than inside
    // this widget: the mode bar belongs to the host, and drawing the intro in
    // the content slot would leave that bar sitting on top of it for five
    // seconds.
    _scheduleIntro(game);

    // A round lives in this widget, not in routes, so a back gesture here would
    // take the board and the scores with it. The board and the question ask
    // first. Setup has nothing to lose yet, and a back press on a screen where
    // nothing has started is a request to leave the mode, not a round to save;
    // the result screen has nothing left to lose either and leaves at once.
    return QuizExitGuard(
      game: _game,
      guard: game.phase == QuizPhase.board || game.phase == QuizPhase.question,
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: _body(game)),
          if (_toast != null)
            Positioned(
              top: AppSpacing.sm,
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: AppColors.hairlineStrong),
                    ),
                    child: Text(
                      _toast!,
                      textAlign: TextAlign.center,
                      style: AppTypography.textTheme.labelMedium?.copyWith(color: AppColors.cream),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Pushes the launch intro once, after the frame that starts the game.
  void _scheduleIntro(QuizGame game) {
    if (_introPlayed || _introRouteOpen || game.phase != QuizPhase.board) {
      return;
    }
    _introRouteOpen = true;
    final bool brief = QuizIntroSession.brief;
    QuizIntroSession.noteGameStarted();
    final int picked = game.categories.length;
    final int rows = game.rows;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _introRouteOpen = false;
        return;
      }
      final NavigatorState navigator = Navigator.of(context, rootNavigator: true);
      unawaited(
        navigator
            .push<void>(
              PageRouteBuilder<void>(
                opaque: true,
                barrierColor: AppColors.ink,
                transitionDuration: Duration.zero,
                reverseTransitionDuration: AppMotion.fast,
                pageBuilder: (BuildContext context, _, _) => QuizLaunchPlayer(
                  picked: picked,
                  rows: rows,
                  short: brief,
                  muted: SettingsScope.settingsOf(context).muted,
                  onDone: () {
                    if (!mounted) {
                      return;
                    }
                    setState(() => _introPlayed = true);
                    navigator.pop();
                  },
                ),
              ),
            )
            .whenComplete(() {
              _introRouteOpen = false;
              if (mounted && !_introPlayed) {
                setState(() => _introPlayed = true);
              }
            }),
      );
    });
  }

  Widget _body(QuizGame game) {
    // A fresh setup means the next start gets its intro again; the phase is the
    // only place that fact lives, so it is read here rather than in a listener.
    switch (game.phase) {
      case QuizPhase.setup:
        return QuizSetupScreen(game: game);
      case QuizPhase.board:
        return QuizBoardScreen(game: game, onToast: _showToast);
      case QuizPhase.question:
        final QuizCurrent? current = game.current;
        if (current == null) {
          return QuizBoardScreen(game: game, onToast: _showToast);
        }
        return QuizQuestionScreen(
          key: ValueKey<String>(current.question.id),
          game: game,
          onToast: _showToast,
          onExplainLifeline: _explainLifeline,
        );
      case QuizPhase.result:
        return VictoryBurst(
          active: game.winnerIndex >= 0,
          child: QuizResultScreen(game: game),
        );
    }
  }
}
