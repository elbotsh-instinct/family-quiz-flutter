import 'dart:async';

import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/game_ui.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_category_grid.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_entrance.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_tea_scale.dart';
import 'package:material_ui/material_ui.dart';

/// Before the first tile: which categories, how many rows, and who is playing.
///
/// The live build's setup screen has more (theme, sound, TV, the question
/// editor); this is the part a family needs to sit down and play, in the same
/// order the HTML puts it: categories, rows, teams, start.
class QuizSetupScreen extends StatefulWidget {
  const QuizSetupScreen({super.key, required this.game});

  final QuizGame game;

  @override
  State<QuizSetupScreen> createState() => _QuizSetupScreenState();
}

class _QuizSetupScreenState extends State<QuizSetupScreen> {
  final Map<String, TextEditingController> _controllers = <String, TextEditingController>{};

  /// The screen's small type, on the ladder rather than at whatever 11.5 the
  /// theme happened to carry. The audit measured ten distinct sizes on this
  /// screen; the caption is one rung and it is used for every one of them.
  static final TextStyle _caption = AppTypography.textTheme.labelSmall!.copyWith(
    fontSize: AppType.caption,
    height: AppType.heightOf(AppType.caption),
    fontWeight: FontWeight.w600,
  );

  /// Rows or the whole table. The selection is the game's, not the view's, so
  /// switching never touches what is picked.
  QuizGroupCopy? _group;

  /// One key per category in whichever view is on screen, so the switch can ask
  /// "where is this card now" and "where is it about to be".
  final Map<String, GlobalKey> _itemKeys = <String, GlobalKey>{};

  /// Selected names whose brass is being drawn by the flight, so the
  /// destination does not paint a second brass border underneath it.
  final Set<String> _muted = <String>{};

  GlobalKey _keyFor(String name) => _itemKeys.putIfAbsent(name, GlobalKey.new);


  QuizGame get game => widget.game;

  @override
  void dispose() {
    for (final TextEditingController controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(String key, String value) {
    return _controllers.putIfAbsent(key, () => TextEditingController(text: value));
  }

  /// Drops controllers for players that no longer exist, so a removed player
  /// cannot leave its old text behind for the next one.
  void _prune() {
    final Set<String> live = <String>{'team0', 'team1'};
    for (int t = 0; t < 2; t++) {
      for (int i = 0; i < game.team(t).players.length; i++) {
        live.add('p$t-$i');
      }
    }
    final List<String> dead = <String>[
      for (final String key in _controllers.keys)
        if (!live.contains(key)) key,
    ];
    for (final String key in dead) {
      _controllers.remove(key)?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    _prune();
    final String? blocker = game.setupBlocker;
    final List<MapEntry<QuizGroupCopy, List<String>>> families = QuizCategoryTable.group(<String>[
      for (final BankCategory category in game.bank.categories) category.name,
    ]);
    final int pickedCount = <String>[
      for (final BankCategory category in game.bank.categories)
        if (game.isSelected(category.name)) category.name,
    ].length;

    // The bar is outside the scroll, so the scroll needs its height as padding:
    // without it the last block can never come out from under the bar, and on a
    // narrow phone the difficulty card's own glass ends up sliced by the button.
    // viewPaddingOf, not paddingOf: the Scaffold above has already taken the
    // bottom inset out of paddingOf, so the reserve was short by exactly the
    // gesture bar and the last card slid under the start button on the phones
    // that have one. viewPaddingOf is the physical inset, whatever has consumed
    // it, so the reserve matches the bar's real height.
    final double barRoom =
        _startBarHeight + MediaQuery.viewPaddingOf(context).bottom + AppSpacing.lg;

    return Column(
      children: <Widget>[
        Expanded(
          child: ShaderMask(
            // The grid is taller than the screen on a phone, so its last visible
            // row is always cut by the viewport. Fading that edge is the sign
            // that there is more below; a hard slice reads as a broken row.
            shaderCallback: (Rect bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[AppColors.maskSolid, AppColors.maskSolid, AppColors.maskClear],
              stops: <double>[0, 0.88, 1],
            ).createShader(bounds),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, barRoom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // The other half of the home card's flight: the header takes the
                // card's place, so the card grows into this block instead of the
                // screen cutting to it.
                QuizEntrance(
                  order: 0,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      // One host on this screen, and he stands inside the header
                      // block below. He used to be drawn twice - once beside the
                      // Hero and once inside it - which read as a mistake in the
                      // first second a family looked at the screen.
                      Expanded(
                        child: Hero(
                          tag: 'mode-card-quiz',
                    // No shuttle copy: the flight from the home card already
                    // lands on this header, and a shuttle drew a second copy of
                    // «الليلة نلعب إيه؟» on top of the real one for the length of
                    // the transition. Hiding it changes nothing else.
                    flightShuttleBuilder: (
                      BuildContext flightContext,
                      Animation<double> animation,
                      HeroFlightDirection direction,
                      BuildContext fromContext,
                      BuildContext toContext,
                    ) => const SizedBox.shrink(),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              HostFigure(
                                beat: CharacterBeat.waiting,
                                height: MediaQuery.sizeOf(context).height * 0.11,
                              ),
                              const SizedBox(width: AppSpacing.s12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      QuizStrings.setupTitle,
                                      style: AppTypography.display(size: AppType.sectionHeader),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'الليلة بتتظبط هنا. اختار التصنيفات، وحدد طول الليلة، وسمّي الفريقين.',
                                      style: _caption.copyWith(color: AppColors.creamMuted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.s8),
                          Row(
                            children: <Widget>[
                              _countPill(QuizStrings.questions(game.bank.totalQuestions)),
                              const SizedBox(width: AppSpacing.s8),
                              _countPill(QuizStrings.categories(game.bank.categoryCount)),
                            ],
                          ),
                        ],
                      ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                QuizEntrance(order: 1, child: _sectionTitle(QuizStrings.categoriesTitle, null)),
                const SizedBox(height: AppSpacing.s8),
                QuizEntrance(
                  order: 2,
                  // One row, sideways. It wrapped to three rows at 320 and ate
                  // the height the grid needs; a chip that runs off the edge is
                  // a peek, which is a sign there is more, not a defect.
                  child: SizedBox(
                    height: 44,
                    // The row scrolls sideways, so its last chip is always cut by
                    // the edge. Fading that edge is the same sign the grid gives
                    // at its foot: the row continues, it is not broken.
                    child: ShaderMask(
                      shaderCallback: (Rect bounds) => const LinearGradient(
                        begin: Alignment.centerRight,
                        end: Alignment.centerLeft,
                        colors: <Color>[AppColors.maskSolid, AppColors.maskSolid, AppColors.maskClear],
                        stops: <double>[0, 0.82, 1],
                      ).createShader(bounds),
                      blendMode: BlendMode.dstIn,
                      child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: <Widget>[
                        _filterChip(
                          label: 'الكل',
                          count: game.bank.categoryCount,
                          picked: game.bank.categories
                              .where((BankCategory c) => game.isSelected(c.name))
                              .length,
                          on: _group == null,
                          onTap: () => setState(() => _group = null),
                        ),
                        for (final MapEntry<QuizGroupCopy, List<String>> family in families)
                          _filterChip(
                            label: family.key.full,
                            count: family.value.length,
                            picked: family.value.where(game.isSelected).length,
                            on: _group == family.key,
                            onTap: () => setState(() => _group = family.key),
                          ),
                      ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                QuizEntrance(
                  order: 3,
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      final int columns = constraints.maxWidth >= 600 ? 4 : 3;
                      const double gap = AppSpacing.s8;
                      final double tile = (constraints.maxWidth - gap * (columns - 1)) / columns;
                      final List<String> names = <String>[
                        for (final BankCategory category in game.bank.categories)
                          if (_group == null ||
                              families.any(
                                (MapEntry<QuizGroupCopy, List<String>> f) =>
                                    f.key == _group && f.value.contains(category.name),
                              ))
                            category.name,
                      ];
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: <Widget>[
                          for (final String name in names)
                            SizedBox(
                              width: tile,
                              // 66, not 78: the tile is a 12 px name with a
                              // check mark, and 78 gave each one 12 px it did
                              // not use. Seven rows means seven of them, so
                              // this is 84 px off the scroll on a 320 phone -
                              // density housekeeping, not a defect closing.
                              height: 66,
                              child: KeyedSubtree(
                                key: _keyFor(name),
                                child: QuizCategoryTile(
                                  name: name,
                                  selected: game.isSelected(name) && !_muted.contains(name),
                                  playable: game.isCategoryPlayable(name),
                                  onTap: () {
                                    unawaited(SoundService.instance.play(SoundCue.tap));
                                    setState(() => game.toggleCategory(name));
                                  },
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                // The tea lives in a card, with its own title and its own edge.
                // A tall object caught by the scroll loses its identity: a glass
                // cut in half is a column of colour, and no gradient fixes that.
                // With a border, the cut reads as "this is something with an
                // edge", which is what a section should look like.
                QuizEntrance(
                  order: 7,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _sectionTitle(QuizStrings.difficultyTitle, null),
                        const SizedBox(height: AppSpacing.sm),
                        QuizTeaScale(
                          value: game.rows,
                          stops: QuizGame.maxRows,
                          onChanged: (int rows) => setState(() => game.setRows(rows)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                QuizEntrance(
                  order: 9,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.hairline),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                QuizStrings.challengeTitle,
                                style: AppTypography.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                QuizStrings.challengeBody,
                                style: AppTypography.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: game.challengeEnabled,
                          activeThumbColor: AppColors.brass,
                          onChanged: (bool value) {
                            setState(() => game.challengeEnabled = value);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                QuizEntrance(order: 10, child: _sectionTitle(QuizStrings.teamsTitle, null)),
                const SizedBox(height: AppSpacing.sm),
                for (int t = 0; t < 2; t++) ...<Widget>[
                  QuizEntrance(order: 11 + t, child: _teamCard(t)),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (blocker != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      blocker,
                      textAlign: TextAlign.center,
                      style: AppTypography.textTheme.labelMedium?.copyWith(
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          ),
          ),
        ),
        // The bar is the call to action, so it arrives with the screen and not
        // before it: on entry it used to be drawn while the middle of the screen
        // was still empty, which asks the player to start a night whose
        // categories they cannot see yet. Last in the stagger, not outside it.
        QuizEntrance(order: 12, child: _startBar(pickedCount, blocker)),
      ],
    );
  }

  Widget _filterChip({
    required String label,
    required int count,
    required int picked,
    required bool on,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.s8),
      // Not a GameButton: that button centres a Flexible label inside a
      // horizontal list and collapses to no width, which painted every chip on
      // top of the last one. A chip is as wide as its own words.
      child: HitFloor(
        onTap: onTap,
        minSize: 44,
        // A chip is as wide as its words: a Container with an alignment fills
        // whatever width it is given, which turned seven chips into seven bars.
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
          height: 40,
          decoration: BoxDecoration(
            color: on ? AppColors.brass : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: on ? AppColors.brass : AppColors.hairlineStrong),
          ),
          // A chip carries a number only when it has something to say: a family
          // partly picked shows how many, in words, because «٤/٦» at 12 px reads
          // as a dash. A family with none picked shows its size, and «الكل»
          // shows nothing at all - the counter plate above already says how many
          // categories there are, and the same number twice on one screen is
          // noise.
          child: Text(
            picked > 0 && picked < count
                ? '$label ${arabicDigits('$picked')} من ${arabicDigits('$count')}'
                : picked >= count && count > 0 && label != 'الكل'
                ? '$label ${arabicDigits('$count')}'
                : label,
            style: _caption.copyWith(
              color: on ? AppColors.onBrass : AppColors.creamDim,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _countPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8, vertical: AppSpacing.s4),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(AppRadius.r8),
      ),
      child: Text(text, style: _caption.copyWith(color: AppColors.creamDim)),
    );
  }

  /// The bar's height without the safe-area inset: its own padding plus the
  /// button. The scroll reserves this much room at its foot.
  static const double _startBarHeight = 58 + AppSpacing.sm * 2;

  /// The start button lives outside the scroll, on the bottom edge of the screen.
  ///
  /// Inside the scroll it sat after the teams block, at the very bottom of a long
  /// page: a family picked a category and then had to know to keep scrolling to
  /// find out how to begin. The bar is on screen from the first pick, so the last
  /// thing they read before starting is how big tonight is.
  Widget _startBar(int pickedCount, String? blocker) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // What the night is, in one line, above the button that starts it:
            // how many categories, how long it runs, and who is playing. The
            // rows matter most - they are how long the family is sitting down.
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.s4),
              child: Text(
                '${QuizStrings.categories(pickedCount)} · '
                '${arabicDigits('${game.rows}')} صفوف · فريقين',
                textAlign: TextAlign.center,
                style: _caption.copyWith(color: AppColors.creamMuted),
              ),
            ),
            GameButton(
          label: _startLabel(pickedCount),
          expand: true,
          minHeight: 58,
          onPressed: blocker == null
              ? () {
                  unawaited(SoundService.instance.play(SoundCue.tap));
                  game.startGame();
                  setState(() {});
                }
              : null,
            ),
          ],
        ),
      ),
    );
  }

  /// «يلا نبدأ، ٦ تصنيفات» - and the Arabic dual, because ٢ تصنيفين is the kind
  /// of thing that makes a screen feel machine-written when it is wrong.
  String _startLabel(int count) {
    if (count == 0) {
      return QuizStrings.start;
    }
    return 'يلا نبدأ، ${QuizStrings.categories(count)}';
  }

  Widget _sectionTitle(String title, String? hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: AppTypography.textTheme.titleLarge),
        if (hint != null) Text(hint, style: _caption),
      ],
    );
  }

  /// «لاعب ١» - where the player stands, shown in the field, never stored.
  String _playerSlot(int index) => 'لاعب ${arabicDigits('${index + 1}')}';

  Widget _teamCard(int index) {
    final QuizTeam team = game.team(index);
    final Color accent = index == 0 ? AppColors.brass : AppColors.teal;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            controller: _controller('team$index', team.name),
            style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.cream),
            decoration: InputDecoration(
              isDense: true,
              labelText: QuizStrings.teamNameLabel,
              labelStyle: _caption,
            ),
            onChanged: (String value) => game.setTeamName(index, value),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (int i = 0; i < team.players.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _controller('p$index-$i', team.players[i]),
                      style: AppTypography.textTheme.bodyLarge?.copyWith(color: AppColors.cream),
                      // The position is a label, never a value: it lives here and
                      // not in the game, so the host can never read it as a name.
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: _playerSlot(i),
                        hintStyle: AppTypography.textTheme.bodyLarge?.copyWith(
                          color: AppColors.creamMuted,
                        ),
                      ),
                      onChanged: (String value) => game.setPlayer(index, i, value),
                    ),
                  ),
                  IconButton(
                    // One tap moves them: the team is the card they are in, so
                    // nothing has to be dragged or explained.
                    onPressed:
                        game.team(index == 0 ? 1 : 0).players.length < QuizGame.maxPlayersPerTeam &&
                            team.players.length > 1
                        ? () => setState(() => game.movePlayer(index, i))
                        : null,
                    tooltip: QuizStrings.movePlayer,
                    iconSize: 16,
                    // Compact density shrank this to 23x44: the floor is a
                    // square, not a height. Third of the three compact
                    // IconButtons the sweep found on these screens.
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.swap_horiz_rounded, color: AppColors.creamMuted),
                  ),
                  IconButton(
                    onPressed: team.players.length > 1
                        ? () => setState(() => game.removePlayer(index, i))
                        : null,
                    tooltip: QuizStrings.removePlayer,
                    iconSize: 16,
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.close_rounded, color: AppColors.creamMuted),
                  ),
                ],
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: team.players.length >= QuizGame.maxPlayersPerTeam
                  ? null
                  : () => setState(() => game.addPlayer(index)),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(
                '${QuizStrings.addPlayer} '
                '(${arabicDigits('${team.players.length}')}/${arabicDigits('${QuizGame.maxPlayersPerTeam}')})',
                style: AppTypography.textTheme.labelMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two ways to read the same 21 categories, side by side and small: swiping a
/// family row, or seeing the whole table at once.
