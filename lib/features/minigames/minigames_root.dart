
import 'dart:math';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/core/widgets/victory_burst.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/evening_ledger.dart';
import 'package:family_quiz/features/minigames/intro/mini_explain_page.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/mini_game.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:family_quiz/features/minigames/widgets/duel_names.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:material_ui/material_ui.dart';

/// The mini-games mode: the menu, and whichever game is open.
///
/// The open game is state rather than a pushed route, so the mode's own top bar
/// keeps its back button meaning "leave the mode" and the game gets a plain
/// «القائمة» way back to the menu. A family that wanders between games should
/// never be three taps deep in a navigation stack to get home.
class MiniGamesRoot extends StatefulWidget {
  const MiniGamesRoot({super.key, this.random, this.screenBuilder});

  /// The shuffle that picks an evening's games, and the random game button.
  /// Null is a real shuffle; a test passes a seeded one so the evening it gets
  /// is the evening it asked for.
  final Random? random;

  /// Builds a game's screen. Null is the app's own switch, which is the only
  /// thing that runs in the app. A test passes a stub so a round can reach its
  /// end card without twelve taps, and the hub's own rule - commit once, ask
  /// only when the game said nothing - is what is being measured.
  final Widget Function(String id, VoidCallback onExit, ValueChanged<int?>? onWinner)? screenBuilder;

  @override
  State<MiniGamesRoot> createState() => _MiniGamesRootState();
}

class _MiniGamesRootState extends State<MiniGamesRoot> {
  MiniGame? _open;
  EveningLedger? _evening;
  bool _settingUpEvening = false;
  bool _askingWinner = false;

  /// What the open game said about its own result, if it has said anything.
  ///
  /// A game that computes a winner declares it here; the round is committed when
  /// the family leaves the game, so a rebuild or a hot reload mid-game cannot
  /// report twice. No declaration means the game could not name a winner - a
  /// draw, or a game left before its end card - and the family is asked.
  bool _hasDeclaration = false;
  int? _declaredWinner;

  MiniGame _byId(String id) => kMiniGames.firstWhere((MiniGame g) => g.id == id);

  void _openGame(MiniGame game) {
    if (!game.ready) {
      return;
    }
    setState(() {
      _clearDeclaration();
      _open = game;
    });
  }

  /// Back from a game. Inside an evening the round is committed before the next
  /// game opens: from the game's own declaration when it made one, and from the
  /// table's answer when it could not.
  void _backToMenu() {
    final EveningLedger? evening = _evening;
    if (evening != null && !evening.finished) {
      if (_hasDeclaration) {
        setState(() {
          evening.commit(_declaredWinner);
          _clearDeclaration();
          _open = evening.finished ? null : _byId(evening.queue[evening.index]);
        });
        return;
      }
      setState(() {
        _open = null;
        _askingWinner = true;
      });
      return;
    }
    setState(() => _open = null);
  }

  /// A game said who won. Recorded, not committed: the round is committed on the
  /// way out, so the end card stays on screen until the family leaves it.
  void _onGameWinner(int? seat) {
    if (_hasDeclaration) {
      return;
    }
    _hasDeclaration = true;
    _declaredWinner = seat;
  }

  void _clearDeclaration() {
    _hasDeclaration = false;
    _declaredWinner = null;
  }

  void _randomGame() {
    final List<MiniGame> ready = kMiniGames.where((MiniGame g) => g.ready).toList();
    if (ready.isEmpty) {
      return;
    }
    _openGame(ready[(widget.random ?? Random()).nextInt(ready.length)]);
  }

  void _startEvening(String one, String two) {
    final List<String> pool =
        kMiniGames
            .where((MiniGame g) => g.ready && g.group == MiniGameGroup.duel)
            .map((MiniGame g) => g.id)
            .toList()
          ..shuffle(widget.random ?? Random());
    final EveningLedger evening = EveningLedger(names: <String>[one, two], queue: pool.take(3).toList());
    setState(() {
      _clearDeclaration();
      _evening = evening;
      _settingUpEvening = false;
      _open = _byId(evening.queue.first);
    });
  }

  void _pickWinner(int player) {
    final EveningLedger? evening = _evening;
    if (!_askingWinner || evening == null || evening.finished) return;
    setState(() {
      evening.commit(player);
      _askingWinner = false;
      _clearDeclaration();
      if (!evening.finished) {
        _open = _byId(evening.queue[evening.index]);
      }
    });
  }

  void _endEvening() {
    setState(() {
      _clearDeclaration();
      _evening = null;
      _open = null;
      _askingWinner = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final EveningLedger? evening = _evening;
    if (_settingUpEvening) {
      return DuelNames(
        onStart: _startEvening,
        labelOne: MinigamesStrings.nameLabelOne,
        labelTwo: MinigamesStrings.nameLabelTwo,
        hint: MinigamesStrings.eveningHint,
      );
    }
    if (_askingWinner && evening != null) {
      return _winnerCard(evening);
    }
    if (evening != null && evening.finished && _open == null) {
      return VictoryBurst(active: true, child: _eveningResult(evening));
    }
    final MiniGame? open = _open;
    if (open == null) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topRight,
            radius: 1.25,
            colors: <Color>[AppColors.tealDeep, AppColors.inkSoft, AppColors.ink],
          ),
        ),
        child: _menu(),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.xs,
            AppSpacing.gutter,
            AppSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    open.title,
                    style: AppTypography.textTheme.titleLarge?.copyWith(
                      color: kMiniIdentities[open.id]?.accent ?? AppColors.brassSoft,
                    ),
                  ),
                ),
              ),
              if (evening != null) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                Text(
                  MinigamesStrings.eveningRound(evening.index + 1, evening.queue.length),
                  style: AppTypography.textTheme.labelSmall?.copyWith(color: AppColors.creamMuted),
                ),
              ],
              const Spacer(),
              TextButton(
                onPressed: _backToMenu,
                style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                child: const Text(MinigamesStrings.backToMenu),
              ),
            ],
          ),
        ),
        Expanded(
          child: GameMotion(key: ValueKey<String>(open.id), event: open.id, child: _game(open)),
        ),
      ],
    );
  }

  Widget _game(MiniGame game) {
    if (widget.screenBuilder case final Widget Function(String, VoidCallback, ValueChanged<int?>?) build) {
      return build(game.id, _backToMenu, _onGameWinner);
    }
    switch (game.id) {
      case 'road':
        return RoadScreen(onExit: _backToMenu, onWinner: _onGameWinner);
      case 'tf':
        return TfScreen(onExit: _backToMenu, onWinner: _onGameWinner);
      case 'buzz':
        return BuzzScreen(onExit: _backToMenu, onWinner: _onGameWinner);
      case 'bid':
        return BidScreen(onExit: _backToMenu, onWinner: _onGameWinner);
      case 'mara':
        return TurnDuelScreen(kind: TurnDuelKind.mara, onExit: _backToMenu, onWinner: _onGameWinner);
      case 'chain':
        return TurnDuelScreen(kind: TurnDuelKind.chain, onExit: _backToMenu, onWinner: _onGameWinner);
      case 'who':
        return WhoScreen(onExit: _backToMenu, onWinner: _onGameWinner);
      case 'bus':
        return BusScreen(onExit: _backToMenu, onWinner: _onGameWinner);
      default:
        return const SizedBox.shrink();
    }
  }

  /// The evening score as two separate widgets, one per player: a single string
  /// with a «·» between two names and two numbers flips in bidi, so «لاعب ١ · ٠»
  /// reads as «لاعب ١ ٠ 0» on the phone.
  Widget _scoreRow(EveningLedger evening, int one, int two) {
    Widget side(String name, int wins) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            name,
            style: AppTypography.textTheme.bodyLarge?.copyWith(color: AppColors.creamMuted),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            arNum(wins),
            key: Key('evening.score.$name'),
            style: AppTypography.textTheme.titleLarge?.copyWith(color: AppColors.brass),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Flexible(
          child: FittedBox(fit: BoxFit.scaleDown, child: side(evening.names[0], one)),
        ),
        const SizedBox(width: AppSpacing.md),
        Text('·', style: AppTypography.textTheme.bodyLarge?.copyWith(color: AppColors.hairline)),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: FittedBox(fit: BoxFit.scaleDown, child: side(evening.names[1], two)),
        ),
      ],
    );
  }

  Widget _menu() {
    final List<MiniGame> duels = kMiniGames
        .where((MiniGame g) => g.group == MiniGameGroup.duel)
        .toList();
    final List<MiniGame> teams = kMiniGames
        .where((MiniGame g) => g.group == MiniGameGroup.team)
        .toList();
    return ListView(
      // The top line carries Arabic ascenders, so it gets real room above it:
      // four pixels put the top of the first line under the edge of the screen.
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxl,
      ),
      children: <Widget>[
        Text(MinigamesStrings.menuNote, style: AppTypography.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: MiniAction(
                label: MinigamesStrings.randomGame,
                icon: Icons.casino_outlined,
                onTap: _randomGame,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: MiniAction(
                label: MinigamesStrings.evening,
                icon: Icons.auto_awesome_outlined,
                onTap: () => setState(() => _settingUpEvening = true),
                primary: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _groupTitle(MinigamesStrings.groupDuel),
        for (final MiniGame game in duels) _card(game),
        const SizedBox(height: AppSpacing.md),
        _groupTitle(MinigamesStrings.groupTeams),
        for (final MiniGame game in teams) _card(game),
      ],
    );
  }

  Widget _groupTitle(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        label,
        style: AppTypography.textTheme.labelMedium?.copyWith(color: AppColors.brass),
      ),
    );
  }

  /// The card says what the game is, who plays it, and how long it takes: a
  /// family choosing what to play next needs the size of the commitment.
  Widget _card(MiniGame game) {
    final bool ready = game.ready;
    final MiniTheme? theme = kMiniThemes[game.id];
    final Color tint = theme?.accent ?? AppColors.teal;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: ready
            ? Color.lerp(theme?.ground ?? AppColors.surface, tint, .14)
            : AppColors.surface.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: ready ? tint.withValues(alpha: 0.5) : AppColors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: ready ? () => _openGame(game) : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: (ready ? tint : AppColors.creamMuted).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(theme?.shapes.radius ?? AppRadius.sm),
                    border: Border.all(color: ready ? tint : AppColors.hairline),
                  ),
                  child: GameMotion(
                    event: game.id,
                    duration: theme?.motion.step ?? AppMotion.base,
                    beat: theme?.shapes.hard == true ? MotionBeat.land : MotionBeat.arrive,
                    child: Icon(
                      _icon(game.id),
                      size: 22,
                      color: ready ? tint : AppColors.creamMuted,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        game.title,
                        style: AppTypography.textTheme.titleLarge?.copyWith(
                          color: ready ? AppColors.cream : AppColors.creamMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(game.description, style: AppTypography.textTheme.bodySmall),
                      const SizedBox(height: AppSpacing.xs),
                      // The explanation is reachable before the game is entered,
                      // not only from the ready screen inside it: a family
                      // choosing what to play next should be able to find out
                      // what a game is without committing to it. The same clip
                      // and the same beats play here and inside the game.
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              ready
                                  ? '${arNum(game.players)} · ${MinigamesStrings.menuMinutes(game.minutes)}'
                                  : MinigamesStrings.comingSoon,
                              style: AppTypography.textTheme.labelSmall?.copyWith(
                                color: ready ? tint : AppColors.creamMuted,
                              ),
                            ),
                          ),
                          if (ready)
                            TextButton.icon(
                              onPressed: () => showMiniExplain(context, game.id),
                              icon: const Icon(Icons.play_circle_outline_rounded, size: 16),
                              label: const Text(MinigamesStrings.introReplay),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.brassSoft,
                                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                                minimumSize: const Size(0, 44),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                textStyle: AppTypography.textTheme.labelSmall,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _icon(String id) {
    return switch (id) {
      'road' => Icons.route_outlined,
      'tf' => Icons.bolt_outlined,
      'buzz' => Icons.touch_app_outlined,
      'bid' => Icons.gavel_outlined,
      'mara' => Icons.repeat_outlined,
      'chain' => Icons.link_outlined,
      'who' => Icons.visibility_off_outlined,
      'bus' => Icons.directions_bus_outlined,
      _ => Icons.sports_esports_outlined,
    };
  }

  Widget _winnerCard(EveningLedger evening) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      child: Center(
        child: MiniPlate(
          label: MinigamesStrings.eveningRound(evening.index + 1, evening.queue.length),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                MinigamesStrings.eveningWhoWon,
                textAlign: TextAlign.center,
                style: AppTypography.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              for (int i = 0; i < evening.names.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                MiniAction(label: evening.names[i], onTap: () => _pickWinner(i), primary: i == 0),
              ],
              const SizedBox(height: AppSpacing.md),
              _scoreRow(evening, evening.wins[0], evening.wins[1]),
              Text(
                evening.index + 1 < evening.queue.length
                    ? 'الجولة الجاية  ·  ${_byId(evening.queue[evening.index + 1]).title}'
                    : 'آخر جولة',
                textAlign: TextAlign.center,
                style: AppTypography.textTheme.bodySmall?.copyWith(color: AppColors.creamMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _eveningResult(EveningLedger evening) {
    final int one = evening.wins[0];
    final int two = evening.wins[1];
    final String line = one == two
        ? MinigamesStrings.eveningDraw
        : MinigamesStrings.eveningWinner(
            one > two ? evening.names[0] : evening.names[1],
            one > two ? one : two,
          );
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      child: Center(
        child: SingleChildScrollView(
          child: MiniPlate(
            label: MinigamesStrings.eveningDone,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  line,
                  textAlign: TextAlign.center,
                  style: AppTypography.textTheme.headlineMedium?.copyWith(
                    color: AppColors.brassSoft,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                _scoreRow(evening, one, two),
                const SizedBox(height: AppSpacing.sm),
                for (final (int index, int? winner) in evening.results.indexed)
                  GameMotion(
                    event: index,
                    delay: Duration(milliseconds: 80 * index),
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        _icon(evening.queue[index]),
                        color: kMiniIdentities[evening.queue[index]]?.accent,
                      ),
                      title: Text(_byId(evening.queue[index]).title),
                      trailing: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .28,
                        ),
                        child: Text(
                          winner == null ? MinigamesStrings.roundDraw : evening.names[winner],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                MiniAction(label: MinigamesStrings.backToMenu, onTap: _endEvening, primary: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
