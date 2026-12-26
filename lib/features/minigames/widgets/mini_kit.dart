import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:material_ui/material_ui.dart';

/// The pieces every mini-game shares so the middle of a screen holds the game
/// rather than empty space.
///
/// A plate is the thing the game handed you — a letter, a category, a statement.
/// A clock is time passing, not a number sitting still. A chip is one fact. The
/// chain is the answers a family has heard so far. They live here because six
/// screens need the same four objects and six copies of them would drift.

/// A card that makes a short piece of content read as an object.
/// The floor under a label this kit draws: 12 rendered pixels, the number the
/// site settled after two real misreadings at 15 and 14.
const double kMiniLabelFloor = 12.5;

class MiniPlate extends StatelessWidget {
  const MiniPlate({
    super.key,
    required this.child,
    this.label,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.fill = false,
    this.surface,
    this.border,
    this.radius,
  });

  final Widget child;

  /// Small line above the content, naming what it is.
  final String? label;

  final EdgeInsets padding;

  /// True when the plate should take the height it is given.
  final bool fill;

  /// The plate's own colour, for a plate that carries a state: a buzzer that is
  /// live, one that has the question, one that is locked out. Defaults to the
  /// shared plate surface.
  final Color? surface;

  /// The plate's outline, for the same reason.
  final Color? border;

  /// Overrides the theme's corner for this one plate. A pill plate holding a
  /// wrapped paragraph clips its own text at the top and bottom of the oval:
  /// the studio keeps its round language in the clock and the buzzers, and the
  /// question sits on a rounded card.
  final double? radius;

  /// Where the plate's content sits, so a test can measure how much of the plate
  /// the content actually uses. A plate that fills the screen with a single line
  /// at the top of it is an empty box with a border, and the pixel scan cannot
  /// see that: the plate's own surface is not background.
  static const Key contentKey = Key('mini_plate.content');

  @override
  Widget build(BuildContext context) {
    final Widget content = Column(
      mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (label != null)
          Text(label!, textAlign: TextAlign.center, style: AppTypography.textTheme.labelMedium),
        if (label != null) const SizedBox(height: AppSpacing.xs),
        // A plate sizes to its content unless it was asked to fill. The Flexible
        // and the Center are what make a fill plate fill, and in a plate that was
        // never asked to fill they were what made it stretch: a Center given the
        // band's height expands to it, and the plate follows. That is why plates
        // were the height of the phone with one row at the top of them.
        if (fill)
          Flexible(
            child: Center(
              child: KeyedSubtree(key: MiniPlate.contentKey, child: child),
            ),
          )
        else
          // Flexible, not a bare child: a Column hands its children an unbounded
          // height, so a plate whose content sizes itself from its own box (the
          // turn board's prompt does) was reading Infinity and falling back to a
          // number that was not its constraint. A Flexible child is given the room
          // the column really has left.
          Flexible(child: KeyedSubtree(key: MiniPlate.contentKey, child: child)),
      ],
    );
    // The plate is the shape language's loudest statement: soft leather, a
    // printed card, a stamped sheet or a metal plaque, all from one theme.
    final MiniTheme? theme = MiniThemeScope.maybeOf(context);
    final double corner = radius ?? theme?.shapes.radius ?? AppRadius.lg;
    final double edge = theme?.shapes.border ?? 1;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[
            surface ?? Color.lerp(AppColors.surfaceRaised, theme?.accent ?? AppColors.brass, .15)!,
            surface ?? (theme == null || theme.light ? AppColors.surface : theme.ground),
          ],
        ),
        borderRadius: BorderRadius.circular(corner),
        border: Border.all(
          color: border ?? (theme?.accent ?? AppColors.brassDeep).withValues(alpha: .54),
          width: edge,
        ),
        boxShadow: theme == null
            ? AppShadows.card
            : <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: theme.shapes.shadow,
                  offset: Offset(0, theme.shapes.shadow / 3),
                ),
              ],
      ),
      child: GameMotion(
        event: label,
        onMount: false,
        duration: theme?.motion.step ?? AppMotion.base,
        child: content,
      ),
    );
  }
}

/// Time passing, as a ring that empties with the number inside it.
///
/// The ring turns danger red in the last three seconds, because a number that
/// only changes value is easy to miss across a table.
/// The smallest a clock ring may be drawn, measured from its own children.
///
/// A clock is a ring with the numeral in it and its unit under it: 28 pixels of
/// numeral plus 22 of label is 50, so a ring under 52 cannot hold both and stops
/// reading as a clock at all. At 52 the numeral paints at 52 / 2.8 = 18.6, which
/// is above the tree's 14-pixel body text, so the digits are still legible at
/// arm's length. Below this the clock is a number on a page, not a countdown.
const double kMiniClockFloor = 52;

class MiniClock extends StatelessWidget {
  const MiniClock({
    super.key,
    required this.left,
    required this.total,
    this.size = 116,
    this.label,
  });

  final int left;
  final int total;
  final double size;

  /// What the number is, under it. A ring with a number in it and no label made
  /// the player guess whether it was seconds, letters or points.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final bool urgent = left <= 3;
    // The ring is the game's own colour, read at build time below the scope; a
    // clock in its last seconds is red on every screen, because that is a fact
    // about time rather than about the room.
    final Color colour = urgent
        ? AppColors.danger
        : (MiniThemeScope.maybeOf(context)?.accent ?? AppColors.brass);
    final double fraction = total <= 0 ? 0 : (left / total).clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: fraction, end: fraction),
      duration: gameMotionEnabled(context) && left > 0
          ? const Duration(milliseconds: 360)
          : Duration.zero,
      curve: Curves.linear,
      builder: (BuildContext context, double value, Widget? child) {
        return SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              SizedBox.square(
                dimension: size,
                child: CircularProgressIndicator(
                  value: value,
                  strokeWidth: 7,
                  backgroundColor: AppColors.hairline,
                  valueColor: AlwaysStoppedAnimation<Color>(colour),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  GameMotion(
                    event: urgent ? left : null,
                    beat: MotionBeat.pulse,
                    onMount: false,
                    child: Text(
                      arNum(left),
                      // The numeral's line has to leave the unit's line room
                      // inside the ring: at the 12.5 px label floor the two are
                      // 28 + 22 = 50 dp in a 48 dp ring on a short phone, so on
                      // a small ring the numeral is drawn a shade smaller rather
                      // than the label dropping under the floor. Measured, not
                      // guessed: 28 and 22 are the two children of the clock's
                      // own column at 320x568 at the cap.
                      style: AppTypography.textTheme.displayLarge?.copyWith(
                        fontSize: size / (size < 52 ? 2.8 : 2.6),
                        color: urgent ? AppColors.danger : AppColors.cream,
                      ),
                    ),
                  ),
                  if (label != null)
                    Text(
                      label!,
                      // The clock's unit is a label a player reads while
                      // deciding how long is left, and labelSmall is 11.5 - under
                      // the 12 px floor the tree keeps for any label. Raised here
                      // rather than in the token: a token change moves every
                      // screen that reaches for a small label, and only this one
                      // was under the floor.
                      style: AppTypography.textTheme.labelSmall?.copyWith(
                        fontSize: kMiniLabelFloor,
                        color: AppColors.creamMuted,
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One fact, as a chip rather than a run-on line.
class MiniChip extends StatelessWidget {
  const MiniChip({
    super.key,
    required this.label,
    this.accent = false,
    this.scale = 1,
    this.onLight = false,
  });

  final String label;
  final bool accent;

  /// Grows the chip for the intro stage, where a chip is the subject rather
  /// than a footnote.
  final double scale;

  /// True when the chip sits on a light material, where a cream chip on cream
  /// paper is not a chip. The lit chip becomes a solid gold one with dark ink.
  final bool onLight;

  @override
  Widget build(BuildContext context) {
    final MiniTheme? theme = MiniThemeScope.maybeOf(context);
    // An accent chip is the game's chip: its ink, its fill and its edge come from
    // the game's own colour rather than from the app's gold. Read here, in this
    // widget's build, which sits below the scope.
    final Color accentInk = theme?.accent ?? AppColors.brass;
    final Color accentEdge = theme?.accent ?? AppColors.brassDeep;
    // A hard theme keeps its corners; a soft one keeps the pill.
    final Radius corner = theme != null && theme.shapes.hard
        ? Radius.circular(theme.shapes.radius)
        : const Radius.circular(AppRadius.pill);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md * scale,
        vertical: AppSpacing.sm * scale,
      ),
      decoration: BoxDecoration(
        color: onLight
            ? (accent ? accentInk : AppColors.cream.withValues(alpha: 0.55))
            : (accent
                  ? accentInk.withValues(alpha: 0.14)
                  : AppColors.surface.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.all(corner),
        border: Border.all(
          color: onLight
              ? (accent ? accentEdge : AppColors.ink.withValues(alpha: 0.25))
              : (accent ? accentEdge : AppColors.hairlineStrong),
        ),
      ),
      child: Text(
        label,
        style: AppTypography.textTheme.labelMedium?.copyWith(
          color: onLight
              ? (accent ? AppColors.onBrass : AppColors.ink.withValues(alpha: 0.75))
              : (accent ? AppColors.brassSoft : AppColors.creamDim),
          fontSize: (AppTypography.textTheme.labelMedium?.fontSize ?? 12) * scale,
        ),
      ),
    );
  }
}

/// The answers heard so far: one chip each, the newest lit, the rest fading back.
///
/// This is the middle of the two turn games. «اتقال 2» in small type is a caption;
/// two chips growing into three is the thing the family is actually watching.
class MiniChain extends StatelessWidget {
  const MiniChain({super.key, required this.count, this.max = 14});

  final int count;

  /// Beyond this the oldest chips stop being drawn, so the row cannot wrap the
  /// screen into a mess on a long chain.
  final int max;

  @override
  Widget build(BuildContext context) {
    if (count == 0) {
      return const SizedBox.shrink();
    }
    // The newest link is the game's own mark, so it takes the game's colour:
    // read here, in this widget's build, which sits below the scope.
    final Color accent = MiniThemeScope.maybeOf(context)?.accent ?? AppColors.brass;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // One row, always. The chain used to be a Wrap, so the seventh chip fell
        // to a second line alone and the plate grew under it in the middle of a
        // round. A chain that fits the width shows the newest answers and lets
        // the oldest fall off the far end, which is what a chain does.
        const double chip = 52;
        const double gap = AppSpacing.xs;
        final int fits = constraints.maxWidth.isFinite
            ? ((constraints.maxWidth + gap) / (chip + gap)).floor()
            : max;
        final int shown = count < max && count < fits ? count : (fits < max ? fits : max);
        final int first = count - shown;
        return ClipRect(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              // Newest first: in a right-to-left row the newest answer is the one
              // at the reading edge, and the chain grows away from it.
              for (int i = shown - 1; i >= 0; i--) ...<Widget>[
                if (i != shown - 1) const SizedBox(width: gap),
                GameMotion(
                  event: first + i,
                  beat: MotionBeat.land,
                  child: _chip(
                    index: first + i + 1,
                    newest: i == shown - 1,
                    age: shown - i - 1,
                    accent: accent,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _chip({
    required int index,
    required bool newest,
    required int age,
    required Color accent,
  }) {
    final double fade = (1 - age * 0.14).clamp(0.25, 1.0);
    return Opacity(
      opacity: fade,
      child: Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: newest ? accent.withValues(alpha: 0.22) : AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: newest ? accent : AppColors.hairline),
        ),
        child: Text(
          arNum(index),
          style: AppTypography.textTheme.labelMedium?.copyWith(
            // The frame takes the accent; the numeral keeps the ink, because a
            // 12 px digit in a muted colour cannot carry the accent too.
            color: newest ? AppColors.cream : AppColors.creamMuted,
          ),
        ),
      ),
    );
  }
}

/// The primary action, in the footer slot where a thumb already is.
class MiniAction extends StatelessWidget {
  const MiniAction({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.danger = false,
    this.icon,
    this.scale = 1,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool danger;
  final IconData? icon;

  /// Grows the button for the intro stage.
  final double scale;

  @override
  Widget build(BuildContext context) {
    // The primary action is the game's own button, so its edge, its fill and its
    // label take the game's accent; a danger action stays red everywhere,
    // because that is a fact about what the button does and not about the room.
    // Read here, in this widget's build, which sits below MiniThemeScope.
    final Color accent = MiniThemeScope.maybeOf(context)?.accent ?? AppColors.brass;
    final Color colour = danger
        ? AppColors.danger
        : primary
        ? accent
        : AppColors.hairlineStrong;
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Material(
        color: danger
            ? AppColors.danger.withValues(alpha: 0.16)
            : primary
            ? Color.lerp(accent, AppColors.cream, .25)
            : AppColors.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: colour),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: 56 * scale),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.md * scale),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(
                    icon,
                    size: 20 * scale,
                    color: primary && !danger ? AppColors.ink : AppColors.cream,
                  ),
                  SizedBox(width: AppSpacing.xs * scale),
                ],
                // A label is allowed to shrink: «كرّر / غلط» with its icon is
                // wider than half a 320dp row, and a Row with a fixed Text in it
                // overflowed the button and painted the tail of the word outside
                // its own border. Two lines and an ellipsis keep every label
                // inside the button it belongs to.
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.textTheme.titleMedium?.copyWith(
                      color: danger
                          ? AppColors.cream
                          : primary
                          ? AppColors.ink
                          : AppColors.creamDim,
                      fontSize: (AppTypography.textTheme.titleMedium?.fontSize ?? 16) * scale,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A lane token: a toy counter, not a person.
///
/// The road is the only place the app draws a piece standing on a board, and the
/// cast sprites are illustrations. A pawn drawn from the same tokens as the rest
/// of the app keeps the mini-games in one visual language.
class MiniToken extends StatelessWidget {
  const MiniToken({super.key, required this.size, this.colour});

  final double size;

  /// A piece's colour. Null means the game's own colour, read at build time
  /// below the theme scope; a caller that needs a player's colour passes one, as
  /// the road does for its two racers.
  final Color? colour;

  @override
  Widget build(BuildContext context) {
    final Color paint = colour ?? (MiniThemeScope.maybeOf(context)?.accent ?? AppColors.brass);
    final double head = size * 0.36;
    final double width = size * 0.7;
    return SizedBox(
      width: width,
      height: size,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          Container(
            width: head,
            height: head,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: paint,
              border: Border.all(color: AppColors.ink, width: 2),
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: width,
            height: size - head - 2,
            decoration: BoxDecoration(
              color: paint,
              border: Border.all(color: AppColors.ink, width: 2),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(size * 0.42),
                bottom: Radius.circular(size * 0.14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One seat of a duel on a single phone.
///
/// A duel here is two people facing each other across one phone, not two people
/// side by side. So everything the far player has to read or press is turned
/// half a turn: the bottom of the screen is theirs, and it is upright from where
/// they sit. The shared board between them - the track, the question, the clock
/// - is never turned.
///
/// One widget for the rule, so four screens cannot each decide for themselves
/// which half of the phone belongs to whom.
class MiniFacing extends StatelessWidget {
  const MiniFacing({super.key, required this.far, required this.child});

  /// True for the player sitting across the phone.
  final bool far;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The flip is gone, everywhere: [far] is kept so the four screens that ask
    // for it still compile, and it no longer turns anything. A row of two chips
    // read «لاعب ١» upright beside «لاعب ٢» rotated, which reads as broken to
    // everyone including the far player; a back control got flipped because the
    // rule was applied by position rather than by whose control it is; and
    // everything shared on these screens - the title, the rules, the score - is
    // one-sided, so a screen cannot be two-sided for its controls alone.
    //
    // A player knows which control is theirs from the name, the colour and a
    // fixed position. None of those need turning.
    return child;
  }
}

/// The largest size at which the widest single word in [text] still fits [width].
///
/// A size computed from the whole string's box lets a long word overflow its
/// line, and Flutter then breaks that word at a character boundary - «الحوت»
/// comes out as «الحو» and «ت». Arabic read that way is a defect, not a wrap. The
/// constraint is the longest word, so the longest word is what gets measured, and
/// the rest of the text wraps at its spaces.
double fitSizeForWidestWord(
  String text,
  TextStyle style,
  double width, {
  required double min,
  required double max,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  if (width <= 0 || text.trim().isEmpty) {
    return max;
  }
  double size = max;
  for (final String word in text.split(RegExp(r'\s+'))) {
    if (word.isEmpty) {
      continue;
    }
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: word,
        style: style.copyWith(fontSize: max),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      textScaler: textScaler,
    )..layout();
    final double wordWidth = painter.width;
    painter.dispose();
    if (wordWidth > width) {
      // The narrowest word wins, and a hair of slack absorbs the rounding
      // between the measurement and the layout that follows it.
      final double fits = max * width / wordWidth * 0.98;
      if (fits < size) {
        size = fits;
      }
    }
  }
  return size.clamp(min, max);
}

/// The largest size at which [text] fits both [width] and [height], with no word
/// broken.
///
/// [fitSizeForWidestWord] only guards the line; a board also has a height, and a
/// FittedBox cannot be used to fill it because its scale is a paint transform -
/// nothing in the layout tree reports the scaled size, so a measurement of the
/// text sees the small size and a check sees an empty plate. This finds the size
/// instead, so the text really is that tall.
/// The size at which one short run of text - a letter, a numeral - fills a box.
///
/// [fitSizeForBlock] measures the line box, and a line box is much taller than
/// the ink inside it: a single Arabic letter drawn at the size that fits its line
/// box leaves a third of the plate as background. This measures the glyph itself,
/// so the thing on screen is the size the plate allows.
double fitSizeForGlyph(
  String text,
  TextStyle style,
  double width,
  double height, {
  required double min,
  required double max,
  double probe = 200,
}) {
  if (text.trim().isEmpty || width <= 0 || height <= 0) {
    return min;
  }
  final TextPainter painter = TextPainter(
    text: TextSpan(
      text: text,
      style: style.copyWith(fontSize: probe),
    ),
    textDirection: TextDirection.rtl,
  )..layout();
  double inkWidth = 0;
  double inkHeight = 0;
  for (final TextBox box in painter.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  )) {
    inkWidth = box.right - box.left > inkWidth ? box.right - box.left : inkWidth;
    inkHeight = box.bottom - box.top > inkHeight ? box.bottom - box.top : inkHeight;
  }
  painter.dispose();
  if (inkWidth <= 0 || inkHeight <= 0) {
    return min;
  }
  final double scale = (width / inkWidth) < (height / inkHeight)
      ? width / inkWidth
      : height / inkHeight;
  return (probe * scale).clamp(min, max);
}

/// The biggest size at which [text] fits a [width] by [height] block.
///
/// It returns **the size you put in the style**, never the painted size. A
/// painted size is a consequence of the reader's scale, not a fact about the
/// block, and a helper that returns one forces every caller to divide by the
/// scaler to get back to something it can write into a [TextStyle] - which is
/// what one call site was doing by hand. The reader's scale lives inside the
/// helper, so the search paints at the scale the reader will see and the number
/// it returns is already the style size. Anything painted is derived from it.
double fitSizeForBlock(
  BuildContext context,
  String text,
  TextStyle style,
  double width,
  double height, {
  required double min,
  required double max,
}) {
  if (width <= 0 || height <= 0 || text.trim().isEmpty) {
    return min;
  }
  final TextScaler textScaler = MediaQuery.textScalerOf(context);
  // The biggest size that fits, exactly: if the text already fits at [max], the
  // search would still stop a fraction under it, and a label that fits does not
  // move by a fraction.
  final TextPainter top = TextPainter(
    text: TextSpan(text: text, style: style.copyWith(fontSize: max)),
    textDirection: TextDirection.rtl,
    textAlign: TextAlign.center,
    textScaler: textScaler,
  )..layout(maxWidth: width);
  final bool maxFits = top.height <= height && top.width <= width + 0.5;
  top.dispose();
  if (maxFits) {
    return max;
  }
  double low = min;
  double high = max;
  for (int pass = 0; pass < 12; pass++) {
    final double mid = (low + high) / 2;
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(fontSize: mid),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      textScaler: textScaler,
    )..layout(maxWidth: width);
    final bool fits = painter.height <= height && painter.width <= width + 0.5;
    painter.dispose();
    if (fits) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return fitSizeForWidestWord(
    text,
    style,
    width,
    min: min,
    max: low,
    textScaler: textScaler,
  );
}

/// How tall [text] paints in [width], in the reader's own size.
///
/// The fit functions above search for a size; this answers the other question a
/// plate has to ask before it spends its height: how much of it a line of text
/// will take once the reader's scale is applied. A caption measured at 1.0 and
/// painted at 2.0 is the same defect as a question fitted at 1.0.
double paintedTextHeight(
  String text,
  TextStyle style,
  double width, {
  TextScaler textScaler = TextScaler.noScaling,
  TextAlign align = TextAlign.center,
}) {
  if (text.trim().isEmpty || width <= 0) {
    return 0;
  }
  final TextPainter painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
    textAlign: align,
    textScaler: textScaler,
  )..layout(maxWidth: width);
  final double height = painter.height;
  painter.dispose();
  return height;
}

/// How wide [text] paints on one line, in the reader's own size.
///
/// The companion to [paintedTextHeight]: a header decides what it can afford by
/// the width a word takes, and a width measured at 1.0 for a reader at 2.0 is the
/// same defect as a height measured that way.
double paintedTextWidth(
  String text,
  TextStyle style,
  double maxWidth, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  if (text.trim().isEmpty || maxWidth <= 0) {
    return 0;
  }
  final TextPainter painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
    textScaler: textScaler,
  )..layout();
  final double width = painter.width;
  painter.dispose();
  return width;
}

/// The biggest font size at which [text] fits a [maxWidth] box and a [maxHeight]
/// band without losing a line. Binary search on a [TextPainter], because a
/// category is three words and a letter is one glyph: guessing a factor for the
/// two of them is how a phrase ends up cut with «…».
double fitWrappedSize(
  BuildContext context,
  String text,
  TextStyle style,
  double maxWidth,
  double maxHeight, {
  int maxLines = 3,
  double min = 12,
  double max = 220,
}) {
  if (maxWidth <= 0 || maxHeight <= 0) {
    return min;
  }
  final TextScaler textScaler = MediaQuery.textScalerOf(context);
  // The biggest size that fits, exactly: if the text already fits at [max], the
  // search would still stop a fraction under it, and a header that fits does not
  // move by a fraction.
  final TextPainter top = TextPainter(
    text: TextSpan(text: text, style: style.copyWith(fontSize: max)),
    textDirection: TextDirection.rtl,
    textAlign: TextAlign.center,
    maxLines: maxLines,
    textScaler: textScaler,
  )..layout(maxWidth: maxWidth);
  final bool maxFits = top.height <= maxHeight &&
      top.width <= maxWidth + 0.5 &&
      !top.didExceedMaxLines;
  top.dispose();
  if (maxFits) {
    return max;
  }
  double low = min;
  double high = max;
  for (int i = 0; i < 14; i++) {
    final double mid = (low + high) / 2;
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(fontSize: mid),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      maxLines: maxLines,
      textScaler: textScaler,
    )..layout(maxWidth: maxWidth);
    // A single glyph wider than the box never reports "too many lines", so the
    // width is checked as well: that is how a letter ran out of the side of its
    // plate.
    if (painter.height <= maxHeight &&
        painter.width <= maxWidth + 0.5 &&
        !painter.didExceedMaxLines) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return low;
}
