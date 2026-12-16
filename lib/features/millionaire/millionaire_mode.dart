import 'dart:async';

import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/mode_explain_page.dart';
import 'package:family_quiz/core/widgets/mode_host.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_sfx.dart';
import 'package:family_quiz/features/millionaire/millionaire_store.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_end_screen.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_start_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_push_in.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// طور منفصل: من سيربح المليون، بسلم جوائز ووسائل مساعدة خاصة.
class MillionaireMode extends GameMode {
  const MillionaireMode();

  @override
  String get id => 'millionaire';

  @override
  String get title => MillionaireStrings.title;

  @override
  String get subtitle => MillionaireStrings.subtitle;

  @override
  String get description => MillionaireStrings.description;

  @override
  IconData get icon => Icons.emoji_events_rounded;

  @override
  ModeAccent get accent => ModeAccent.sapphire;

  /// The studio is the set: its stage starts at the top of the screen, and the
  /// app's bar above it covered the top of the studio on every screen.
  @override
  bool get showsModeBar => false;

  @override
  String? get explainerClip => 'millionaire';

  @override
  String? get explainerScript => MillionaireStrings.explainer;

  @override
  ModeExplainStage? get explainerStage => millionaireExplainStage;

  @override
  Widget build(BuildContext context) {
    return const MillionaireRoot();
  }

  @override
  Route<void>? route(BuildContext context) {
    final RenderObject? box = context.findRenderObject();
    final Rect? from = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    return PageRouteBuilder<void>(
      settings: RouteSettings(name: '/mode/$id'),
      // From the design page's motion table; the table has no entrance of its
      // own, and a transition longer than half a second reads as a slow game.
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (BuildContext context, Animation<double> a, Animation<double> b) =>
          ModeHost(mode: this, showBar: showsModeBar),
      transitionsBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondary,
        Widget child,
      ) => MillionairePushIn(from: from, animation: animation, child: child),
    );
  }
}

/// Owns the bank, the run and the saved state, and shows the screen for the
/// phase the run is in.
///
/// The bank is bundled (`assets/bank/ml/questions.json`), because a family plays
/// without a network. It is parsed strictly; a bank that fails a rule shows an
/// error with the rule's own words instead of a half-filled ladder.
class MillionaireRoot extends StatefulWidget {
  const MillionaireRoot({super.key, this.bankLoader, this.store});

  /// Reads the bank JSON. Overridden in tests; production reads the asset.
  final Future<String> Function()? bankLoader;

  /// Where a run is kept between launches. Overridden in tests.
  final MillionaireStore? store;

  @override
  State<MillionaireRoot> createState() => _MillionaireRootState();
}

class _MillionaireRootState extends State<MillionaireRoot> {
  late final MillionaireStore _store = widget.store ?? MillionaireStore();

  /// Every id the player has met, so a second run in the same night is fresh
  /// questions wherever the bank allows it.
  final Set<String> _seen = <String>{};

  MillionaireBank? _bank;
  MillionaireGame? _game;

  /// A run found on disk. It waits on the start screen until the player asks
  /// for it: opening the mode used to restore it straight into play, so the
  /// first thing a player saw was somebody else's name on somebody else's
  /// rung, on question two.
  MillionaireGame? _resume;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_boot());
  }

  @override
  void dispose() {
    _game?.removeListener(_onChanged);
    _game?.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    try {
      final String raw =
          await (widget.bankLoader ?? () => rootBundle.loadString(kMillionaireBankAsset))();
      final MillionaireBank bank = MillionaireBank.parse(raw);
      final Map<String, Object?>? saved = await _store.read();
      MillionaireGame? restored;
      if (saved != null) {
        final Object? seen = saved['seen'];
        if (seen is List) {
          _seen.addAll(seen.whereType<String>());
        }
        final Object? run = saved['run'];
        if (run != null) {
          try {
            restored = MillionaireGame.restore(bank, run)..addListener(_onChanged);
          } on MillionaireBankFormatException {
            // A save from another bank version, or one that no longer parses:
            // a fresh ladder is the honest answer, and the old file is replaced
            // on the next write.
            restored = null;
          }
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _bank = bank;
        _resume = restored;
        _loading = false;
      });
    } on MillionaireBankFormatException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = MillionaireStrings.waiting;
        _loading = false;
      });
    }
  }

  void _onChanged() {
    if (!mounted) {
      return;
    }
    setState(() {});
    unawaited(_persist());
  }

  Future<void> _persist() async {
    final MillionaireGame? game = _game;
    if (game == null) {
      return;
    }
    await _store.write(<String, Object?>{
      'seen': _seen.toList(),
      'run': game.isOver ? null : game.toJson(),
    });
  }

  /// Picks up the saved run, and only when the player asks for it.
  void _resumeRun() {
    final MillionaireGame? saved = _resume;
    if (saved == null) {
      return;
    }
    saved.addListener(_onChanged);
    setState(() {
      _game = saved;
      _resume = null;
    });
  }

  void _start(String name) {
    final MillionaireBank? bank = _bank;
    if (bank == null) {
      return;
    }
    // A fresh start replaces the saved run: leaving it on disk would offer it
    // again after this one ends.
    _resume?.removeListener(_onChanged);
    _resume?.dispose();
    _resume = null;
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(seen: _seen),
    )..addListener(_onChanged);
    game.setName(name);
    setState(() => _game = game);
    unawaited(_persist());
  }

  void _playAgain() {
    final MillionaireGame? previous = _game;
    final String name = previous?.playerName ?? '';
    previous?.removeListener(_onChanged);
    previous?.dispose();
    setState(() => _game = null);
    _start(name);
  }

  void _exit() {
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.brass));
    }
    final String? error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                MillionaireStrings.waiting,
                textAlign: TextAlign.center,
                style: AppTypography.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(error, textAlign: TextAlign.center, style: AppTypography.textTheme.bodySmall),
            ],
          ),
        ),
      );
    }

    final double width = MediaQuery.sizeOf(context).width;
    final bool compact = width < 420;
    final MillionaireGame? game = _game;

    if (game == null) {
      return MillionaireStartScreen(
        onStart: _start,
        onResume: _resume == null ? null : _resumeRun,
        compact: compact,
      );
    }
    if (game.isOver) {
      return MillionaireEndScreen(
        game: game,
        onPlayAgain: _playAgain,
        onExit: _exit,
        sfx: const MillionaireSoundSfx(),
      );
    }
    return MillionaireQuestionScreen(game: game, sfx: const MillionaireSoundSfx());
  }
}
