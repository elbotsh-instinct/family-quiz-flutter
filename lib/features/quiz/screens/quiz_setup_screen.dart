import 'dart:async';

import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_category_grid.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_entrance.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_family_rows.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_selection_flight.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_tea_scale.dart';
import 'package:flutter/services.dart';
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

  /// Rows or the whole table. The selection is the game's, not the view's, so
  /// switching never touches what is picked.
  bool _grid = false;

  /// One key per category in whichever view is on screen, so the switch can ask
  /// "where is this card now" and "where is it about to be".
  final Map<String, GlobalKey> _itemKeys = <String, GlobalKey>{};

  /// Selected names whose brass is being drawn by the flight, so the
  /// destination does not paint a second brass border underneath it.
  Set<String> _muted = <String>{};

  GlobalKey _keyFor(String name) => _itemKeys.putIfAbsent(name, GlobalKey.new);

  Rect? _rectOf(String name) {
    final RenderObject? box = _itemKeys[name]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) {
      return null;
    }
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Rows <-> grid, with the selected cards flying between the two positions.
  Future<void> _switchView(bool grid) async {
    if (grid == _grid) {
      return;
    }
    final List<String> selected = <String>[
      for (final BankCategory category in game.bank.categories)
        if (game.isSelected(category.name)) category.name,
    ];
    final Map<String, Rect> from = <String, Rect>{
      for (final String name in selected)
        if (_rectOf(name) != null) name: _rectOf(name)!,
    };

    setState(() {
      _grid = grid;
      _itemKeys.clear();
      _muted = selected.toSet();
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      return;
    }

    final Map<String, Rect> to = <String, Rect>{
      for (final String name in selected)
        if (_rectOf(name) != null) name: _rectOf(name)!,
    };

    if (from.isEmpty || to.isEmpty) {
      setState(() => _muted = <String>{});
      return;
    }

    final OverlayState? overlay = Overlay.maybeOf(context);
    if (overlay == null) {
      setState(() => _muted = <String>{});
      return;
    }
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (BuildContext context) => QuizSelectionFlight(
        from: from,
        to: to,
        onDone: () {
          entry.remove();
          if (mounted) {
            setState(() => _muted = <String>{});
          }
        },
      ),
    );
    overlay.insert(entry);
  }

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
                      // The host greets the setup, and his height is a share of
                      // the screen's own height, not a fixed 120 px: a fixed
                      // height is 18.75% of a 640-tall phone and 14.2% of an
                      // 844-tall one, so the same figure read as a sticker on
                      // the small phone and as a person on the big one.
                      HostFigure(
                        beat: CharacterBeat.waiting,
                        height: MediaQuery.sizeOf(context).height * 0.22,
                      ),
                      const SizedBox(width: AppSpacing.sm),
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
                      // The view switch sits against the header block - title and
                      // the count under it - rather than beside the «التصنيفات»
                      // label alone, where it was centred on one line and read as
                      // floating next to the title.
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  QuizStrings.setupTitle,
                                  style: AppTypography.display(size: 26),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  // One numeral system on the line, Arabic-Indic, with the Arabic
                                  // thousands separator. The version lives on the home screen, not
                                  // here: this line is what the night contains, not a spec sheet.
                                  '${QuizStrings.questions(game.bank.totalQuestions)} · '
                                  '${QuizStrings.categories(game.bank.categoryCount)}',
                                  style: AppTypography.textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          // «عرض» names what the control does. Without it the
                          // segment «صفوف» sat on the same screen as the tea
                          // card's «الصفوف», which counts how many rows of
                          // questions are played - two meanings, one word.
                          Text('عرض', style: AppTypography.textTheme.labelSmall),
                          const SizedBox(width: AppSpacing.xs),
                          _ViewSwitch(
                            grid: _grid,
                            onChanged: (bool grid) {
                              unawaited(HapticFeedback.selectionClick());
                              unawaited(_switchView(grid));
                            },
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
                const SizedBox(height: AppSpacing.sm),
                if (!_grid)
                  QuizEntrance(
                    order: 2,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs, start: 2),
                      child: Text(
                        QuizStrings.categoriesHint,
                        style: AppTypography.textTheme.labelSmall,
                      ),
                    ),
                  ),
                if (_grid)
                  QuizEntrance(
                    order: 3,
                    child: QuizCategoryGrid(
                      keyOf: _keyFor,
                      muted: _muted,
                      bankNames: <String>[
                        for (final BankCategory category in game.bank.categories) category.name,
                      ],
                      isSelected: game.isSelected,
                      isPlayable: game.isCategoryPlayable,
                      onToggle: (String name) {
                          unawaited(SoundService.instance.play(SoundCue.tap));
                          setState(() => game.toggleCategory(name));
                        },
                    ),
                  ),
                if (!_grid)
                  for (final (int index, MapEntry<QuizGroupCopy, List<String>> family)
                      in families.indexed) ...<Widget>[
                    QuizEntrance(
                      order: 3 + index,
                      child: QuizFamilyRow(
                        keyOf: _keyFor,
                        muted: _muted,
                        label: family.key.full,
                        categories: family.value,
                        isSelected: game.isSelected,
                        isPlayable: game.isCategoryPlayable,
                        onToggle: (String name) {
                          unawaited(SoundService.instance.play(SoundCue.tap));
                          setState(() => game.toggleCategory(name));
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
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
        if (pickedCount > 0) _startBar(pickedCount, blocker),
      ],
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
        child: SizedBox(
          height: 58,
          child: FilledButton(
            onPressed: blocker == null
                ? () {
                    unawaited(SoundService.instance.play(SoundCue.tap));
                    game.startGame();
                    setState(() {});
                  }
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.brass,
              foregroundColor: AppColors.ink,
              disabledBackgroundColor: AppColors.surfaceHigh,
              textStyle: AppTypography.textTheme.titleLarge,
            ),
            child: Text(_startLabel(pickedCount)),
          ),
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
        if (hint != null) Text(hint, style: AppTypography.textTheme.labelSmall),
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
              labelStyle: AppTypography.textTheme.labelSmall,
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
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.swap_horiz_rounded, color: AppColors.creamMuted),
                  ),
                  IconButton(
                    onPressed: team.players.length > 1
                        ? () => setState(() => game.removePlayer(index, i))
                        : null,
                    tooltip: QuizStrings.removePlayer,
                    iconSize: 16,
                    visualDensity: VisualDensity.compact,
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
class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.grid, required this.onChanged});

  final bool grid;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _seg(context, 'صفوف', !grid, () => onChanged(false)),
          const SizedBox(width: 2),
          _seg(context, 'جدول', grid, () => onChanged(true)),
        ],
      ),
    );
  }

  Widget _seg(BuildContext context, String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: on ? AppColors.surfaceHigh : AppColors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.sm - 3),
          border: Border.all(
            color: on ? AppColors.brass.withValues(alpha: 0.7) : AppColors.transparent,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.textTheme.labelSmall?.copyWith(
            color: on ? AppColors.cream : AppColors.creamMuted,
            fontWeight: on ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
