import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:material_ui/material_ui.dart';

/// The two names a duel is played with.
///
/// Every duel starts here: two fields, already filled with «لاعب 1» and «لاعب 2»
/// so a player can start without typing, and a start button. A family plays by
/// name, and a name typed once is what the whole round prints — the turn line,
/// the verdicts and the finish card all read it from the game.
class DuelNames extends StatefulWidget {
  const DuelNames({
    super.key,
    required this.onStart,
    this.one,
    this.two,
    this.labelOne = MinigamesStrings.nameLabelOne,
    this.labelTwo = MinigamesStrings.nameLabelTwo,
    this.defaultOne = MinigamesStrings.playerOne,
    this.defaultTwo = MinigamesStrings.playerTwo,
    this.hint = MinigamesStrings.namesHint,
  });

  /// Called with the two names, trimmed and never empty.
  final void Function(String one, String two) onStart;

  /// The names to start from. Null uses the defaults.
  final String? one;
  final String? two;

  /// What the two fields are called, and what they hold when nothing is typed.
  /// A team game passes the team labels so the same screen asks for team names.
  final String labelOne;
  final String labelTwo;
  final String defaultOne;
  final String defaultTwo;

  /// One line saying what the game is, above the start button: the game passes
  /// its own sentence, so the screen before a round is not a box with one word in
  /// it.
  final String hint;

  @override
  State<DuelNames> createState() => _DuelNamesState();
}

class _DuelNamesState extends State<DuelNames> {
  /// The game's own colour. This widget is built inside the screen, which is
  /// inside `MiniIntroReplay`'s `MiniThemeScope`, so reading the scope here is
  /// below it and finds the theme. (A getter on the SCREEN's State does not: that
  /// element is above the scope, which is how an earlier version painted brass
  /// on seven screens and still moved the goldens.)
  Color get _accent => MiniThemeScope.maybeOf(context)?.accent ?? AppColors.brass;
  // Empty until someone types: the default name is the field's hint, so a name
  // nobody chose does not read like a name somebody typed. Starting a round with
  // a field left empty uses the default, which is what the hint promises.
  late final TextEditingController _one = TextEditingController(text: widget.one ?? '');
  late final TextEditingController _two = TextEditingController(text: widget.two ?? '');

  @override
  void dispose() {
    _one.dispose();
    _two.dispose();
    super.dispose();
  }

  void _start() {
    final String one = _one.text.trim();
    final String two = _two.text.trim();
    widget.onStart(one.isEmpty ? widget.defaultOne : one, two.isEmpty ? widget.defaultTwo : two);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xl,
      ),
      // The two fields are the screen's content, so they own the middle inside
      // one plate rather than floating in it. No scroll view here: a plate that
      // grows into the band needs a bounded height, and a scroll view gives it an
      // unbounded one.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // One plate per name, each the height of its field, then one card that
          // says what the game is and holds the start button. The button used to
          // sit in an Expanded and filled it: a bordered box six tenths of the
          // screen tall with one word in the middle of it.
          const Spacer(),
          MiniPlate(child: _field(widget.labelOne, _one, widget.defaultOne)),
          const SizedBox(height: AppSpacing.md),
          MiniPlate(child: _field(widget.labelTwo, _two, widget.defaultTwo)),
          const SizedBox(height: AppSpacing.md),
          MiniPlate(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  widget.hint,
                  textAlign: TextAlign.center,
                  style: AppTypography.textTheme.bodyLarge?.copyWith(
                    fontSize: AppTypeSize.reading,
                    color: AppColors.creamDim,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _startButton(),
              ],
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _startButton() {
    return Material(
      color: _accent.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: _accent),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _start,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          child: Text(
            MinigamesStrings.startRace,
            style: AppTypography.textTheme.titleLarge?.copyWith(color: _accent),
          ),
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController controller, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(label, style: AppTypography.textTheme.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          controller: controller,
          textInputAction: TextInputAction.done,
          style: AppTypography.textTheme.titleLarge,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppTypography.textTheme.titleLarge?.copyWith(
              color: AppColors.creamMuted.withValues(alpha: 0.55),
              fontWeight: FontWeight.w400,
            ),
            filled: true,
            fillColor: AppColors.surfaceRaised,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.lg,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColors.hairlineStrong),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColors.hairlineStrong),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: _accent),
            ),
          ),
        ),
      ],
    );
  }
}
