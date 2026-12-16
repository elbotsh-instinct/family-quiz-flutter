import 'dart:math' as math;

import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/mode_explain_page.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:material_ui/material_ui.dart';

/// The board explaining itself: the visual body of «كويز العيلة»'s explanation.
///
/// Every time below is a word in `assets/audio/explain_quiz.wav`, measured off
/// the clip. The stage draws the board screen the family already knows (the two
/// team cards, seven category rows, three columns of ١٠ / ٢٠ / ٣٠), and then
/// makes three things happen on it:
///
///  * the board deals itself row by row while he says "a board of categories";
///  * the three columns light one at a time, on «سهل بعشرة», «ومتوسط بعشرين» and
///    «وصعب بثلاثين», so a column is understood as a price;
///  * the turn moves from one team card to the other on «الفريقان يتناوبان»;
///  * a ٢٠ tile lifts out of the board, takes a ✗ on «والخطأ», and its number
///    rolls down to ١٠ as it lands on the other team on «فرصة بنصف النقاط»;
///  * a second ٢٠ tile lifts out, the choices medal rises, four answer plates
///    flip up, and its number rolls to ١٠ on «تنصّف نقاط السؤال».
///
/// One visual verb, a number cut in half, used twice. The steal and the choices
/// lifeline are the two rules that change what a question is worth, and the
/// family should leave having seen the same thing happen twice.
///
/// The stage is a pure function of its `seconds`: no controllers, no implicit
/// animations, nothing that survives a rebuild, so any moment of the piece can
/// be captured and looked at.
abstract final class QuizExplainBeats {
  /// The clip's length. Progress is mapped onto this, not onto the page's own
  /// duration, so the picture keeps its timing when the phone is muted and the
  /// page falls back to its silent pace.
  static const double total = 18.64;

  /// «لوحة تصنيفات» - the board starts dealing.
  static const double deal = 0.22;

  /// «وثلاثة صفوف» - the three price columns are named.
  static const double rows = 1.86;

  /// «سهل بعشرة» / «ومتوسط بعشرين» / «وصعب بثلاثين» - one column per word.
  static const double easy = 3.52;
  static const double medium = 4.66;
  static const double hard = 6.22;

  /// «الفريقان يتناوبان» - the turn moves to the second card.
  static const double teams = 8.01;

  /// «والخطأ» - the lifted tile takes the cross.
  static const double wrong = 9.94;

  /// «يفتح للخصم» - the tile crosses to the other team.
  static const double steal = 10.77;

  /// «فرصة بنصف النقاط» - ٢٠ rolls down to ١٠.
  static const double half = 12.18;

  /// «والاختيارات» - the medal rises.
  static const double choices = 14.24;

  /// «وسيلة مساعدة» - four answer plates flip up.
  static const double plates = 15.29;

  /// «تنصّف نقاط السؤال» - the second roll.
  static const double halveQuestion = 16.81;

  /// The last frame's slow push, so the piece settles instead of stopping.
  static const double settle = 18.24;

  /// How long a roll takes: fast enough to read as a mechanism, slow enough to
  /// follow the digits.
  static const double roll = 0.45;

  /// The three columns, in the order he names them, and what they are worth.
  static const List<int> columnPoints = <int>[10, 20, 30];
}

/// The caption, clause by clause.
///
/// The seam hands three sentences; the voice speaks in clauses, and a caption
/// that changes three times in eighteen seconds is a caption nobody reads. The
/// words are the seam's own, split on «،» and «:», so the stage invents no copy.
/// Only the moments they change are new, and each one was measured off the clip.
abstract final class QuizExplainCaption {
  /// When each clause starts, in seconds against `assets/audio/explain_quiz.wav`:
  /// «لوحة تصنيفات» 0.24, «سهل بعشرة» 3.52, «ومتوسط بعشرين» 4.66, «وصعب
  /// بثلاثين» 6.22, «الفريقان يتناوبان» 8.01, «والخطأ...» 9.94, «والاختيارات...»
  /// 14.24. Seven clauses, seven lines, seven moments.
  static const List<double> onsets = <double>[
    0.24,
    3.52,
    4.66,
    6.22,
    8.01,
    9.94,
    14.24,
  ];

  static List<String> clausesOf(List<String> sentences) {
    final List<String> out = <String>[];
    for (final String sentence in sentences) {
      for (final String part in sentence.split(RegExp(r'[.،:؛]'))) {
        final String clause = part.trim();
        if (clause.isNotEmpty) {
          out.add(clause);
        }
      }
    }
    return out;
  }

  static int indexAt(double seconds) {
    int index = 0;
    for (int i = 0; i < onsets.length; i++) {
      if (seconds >= onsets[i]) {
        index = i;
      }
    }
    return index;
  }
}

/// The seam's entry point: the page hands a frame, the stage draws it.
Widget quizExplainStage(BuildContext context, ModeExplainFrame frame) {
  final double seconds = frame.progress * QuizExplainBeats.total;
  final List<String> clauses = QuizExplainCaption.clausesOf(frame.sentences);
  final int index = QuizExplainCaption.indexAt(seconds);
  return QuizExplainStage(
    seconds: seconds,
    title: frame.title,
    accent: frame.accent,
    sentence: clauses.isEmpty ? '' : clauses[index.clamp(0, clauses.length - 1)],
    sentenceIndex: index,
    reduceMotion: frame.reduceMotion,
  );
}

/// Seven real bank categories: his own list from the night he set the rules, so
/// the board in the explanation is the board.
const List<String> _categories = <String>[
  'دين',
  'جغرافيا',
  'تاريخ',
  'كورة قدم',
  'ألغاز',
  'معلومات عامة',
  'من أنا',
];

/// Which cell the piece lifts out of the board, row first, then the column.
///
/// The steal lifts the middle of the board's ٢٠ column. The choices lifeline
/// lifts a ٣٠ instead, because ٣٠ halves to ١٥ and ١٥ appears nowhere else on
/// the screen: ١٠ was doing three jobs at once (the easy tier's price behind,
/// the half the other team just stole, and the halved question in the plate) and
/// nobody could tell which ١٠ the caption meant.
const int _heroRow = 3;
const int _stealColumn = 1;
const int _choicesColumn = 2;

/// The rise the card makes as it arrives, and the margin it must keep over the
/// content it holds. The rise has to stay smaller than the margin or the card
/// slides out from under the tile it was built for; the assert inside the
/// question panel is what keeps the next person from raising one without the
/// other.
const double _cardRise = 10;
const double _cardMargin = 14;

class QuizExplainStage extends StatelessWidget {
  const QuizExplainStage({
    super.key,
    required this.seconds,
    required this.title,
    required this.accent,
    required this.sentence,
    required this.sentenceIndex,
    this.reduceMotion = false,
    this.bare = false,
  });

  /// Where the piece is, in seconds against [QuizExplainBeats.total].
  final double seconds;
  final String title;
  final Color accent;
  final String sentence;
  final int sentenceIndex;
  final bool reduceMotion;

  /// Paint the room and nothing else.
  ///
  /// For the band guard's reference: the stage with no content on it, so that
  /// everything the piece draws - the caption card included - counts as content.
  /// A reference that draws the card says "this part does not count", which is a
  /// hole in the mask by another name.
  final bool bare;

  /// A beat as 0-1 with its own easing.
  ///
  /// Reduce-motion keeps the order and drops the travel: a beat is either
  /// arrived or not, and nothing crosses the screen on the way.
  double _at(double from, double to, {Curve curve = AppMotion.standard}) {
    if (seconds >= to) {
      return 1;
    }
    if (seconds <= from) {
      return 0;
    }
    if (reduceMotion) {
      return 1;
    }
    // Clamped, because a spring curve overshoots and an overshoot is right for a
    // scale and a crash for an opacity.
    return curve.transform((seconds - from) / (to - from)).clamp(0.0, 1.0);
  }

  /// A beat that overshoots: right for a scale, a rect or a slide, never for an
  /// opacity, which is why it does not go through [_at]'s clamp.
  double _spring(double from, double to) {
    if (seconds >= to) {
      return 1;
    }
    if (seconds <= from) {
      return 0;
    }
    if (reduceMotion) {
      return 1;
    }
    return AppMotion.spring.transform((seconds - from) / (to - from));
  }

  /// A beat that comes and goes.
  double _during(double from, double to, {double edge = 0.18}) {
    return _at(from, from + edge) * (1 - _at(to - edge, to));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double w = box.maxWidth;
        final double h = box.maxHeight;
        final double s = math.min(w / 364, h / 867).clamp(0.62, 2.6);
        // The recession belongs to the card's life, not to the section.
        //
        // One value, read by everything that steps back: the veil, the price
        // heads, the marker and the board's own dim. It used to be a
        // section-level span that ran to the end of the clip, so the veil painted
        // a full-frame ink layer at 0.34 * recede from 9.39 to 18.24 - the whole
        // of the 28% drop in board luminance at 14.24 (53.48 to 38.54, which the
        // veil predicts to a decimal) - and the price heads stayed faded through
        // the plates phase. Two dimming mechanisms on two clocks is the defect;
        // this is the one clock.
        final double recede = math.max(
          _during(QuizExplainBeats.wrong - 0.05, QuizExplainBeats.choices - 0.15, edge: 0.45),
          _during(QuizExplainBeats.plates + 0.05, QuizExplainBeats.settle, edge: 0.45),
        );
        final _Geometry g = _Geometry(w: w, h: h, s: s, recede: recede);

        final double settle = 0.035 * _at(QuizExplainBeats.settle, QuizExplainBeats.total);

        if (bare) {
          // The room IS the reference: it is the piece's own backdrop, painted
          // in every frame. A reference without it made every row differ from
          // the reference for a reason that has nothing to do with content, and
          // the scan read 0.0% of 867 rows on six different moments - a
          // measurement that cannot fail. Content is everything above the room.
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.hairline),
              gradient: AppGradients.room,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: _room(g),
            ),
          );
        }

        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.hairline),
            gradient: AppGradients.room,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                _room(g),
                Transform.scale(
                  scale: 1 + settle,
                  alignment: const Alignment(0, 0.25),
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      _columns(g),
                      // Which state the board is in, for a gate that has to tell
                      // "a card's entrance over a board at full presence" from
                      // "an empty card over a board that has stepped back".
                      SizedBox.shrink(
                        key: g.recede >= 0.5
                            ? const Key('quiz.explain.board.receded')
                            : const Key('quiz.explain.board.resting'),
                      ),
                      _board(g),
                      _veil(g),
                      // The scoreboard stays lit while the card is open: it is
                      // where the half lands, so it cannot be behind the veil.
                      _teamCards(g),
                      _host(g),
                      _questionPanel(g),
                      _focus(g),
                      _choices(g),
                      _caption(g),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------- background

  /// The lamp over the table, and the table's own line. It comes up first,
  /// because a board does not switch on in a dark room: the light arrives, then
  /// the game.
  Widget _room(_Geometry g) {
    final double up = _at(0, 0.9, curve: AppMotion.emphasized);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.45),
              radius: 0.95,
              colors: <Color>[
                AppColors.brass.withValues(alpha: 0.18 * up),
                AppColors.inkClear,
              ],
              stops: const <double>[0, 1],
            ),
          ),
        ),
        // A dim behind the board while a tile is out of it: the game does the
        // same when a question opens, and it is what keeps the lifted tile the
        // brightest thing in the frame.
        Positioned.fill(
          child: ColoredBox(
            color: AppColors.ink.withValues(
              // Gone: the veil is the one thing that takes the board back now.
              // Three alphas on the same window multiplied the board down to
              // about four per cent, which is a blackout, not a recession.
              alpha: 0,
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------- team cards

  /// The two team cards from the top of the board screen, and the word «دور»
  /// moving between them: the turn is the rule, so the turn is the motion.
  Widget _teamCards(_Geometry g) {
    final double enter = _at(0.05, 0.55, curve: AppMotion.emphasized);
    final double pass = _at(QuizExplainBeats.teams, QuizExplainBeats.teams + 0.7, curve: AppMotion.emphasized);
    // The scoreboard is alive, and only twice: team one takes the ٣٠ when the
    // third price is named (a question won), and team two takes the stolen ١٠
    // when the half lands. Nothing else on the screen moves a number.
    final double won = _at(QuizExplainBeats.hard + 0.45, QuizExplainBeats.hard + 0.95);
    final double stolen = _at(QuizExplainBeats.half + 0.30, QuizExplainBeats.half + 0.80);
    // The bump is an event, not a state: it fades back to nothing so the number
    // stops glowing once the points have landed.
    final double wonFlash = _during(QuizExplainBeats.hard + 0.45, QuizExplainBeats.hard + 1.15, edge: 0.18);
    final double stolenFlash = _during(QuizExplainBeats.half + 0.30, QuizExplainBeats.half + 1.00, edge: 0.18);
    return Positioned(
      left: g.cardsLeft,
      right: g.gutter,
      top: g.teamTop,
      child: Opacity(
        opacity: enter,
        child: Transform.translate(
          offset: Offset(0, -16 * g.s * (1 - enter)),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _TeamCard(
                  s: g.s,
                  name: QuizStrings.teamOne,
                  color: AppColors.clay,
                  active: 1 - pass,
                  chip: 1 - pass,
                  score: 30 * won,
                  plus: wonFlash,
                  // The ✗ lands on the team that answered, not on the tile: the
                  // question is still there and still worth ٢٠ to the other
                  // team, which is the whole rule he is saying at that second.
                  // The mark's own window, wide enough for two pen strokes: it
                  // used to be drawn inside a 220 ms fade, so both strokes
                  // landed as a single snap.
                  crossed: _at(QuizExplainBeats.wrong, QuizExplainBeats.wrong + 0.32, curve: Curves.easeOut) *
                      (1 - _at(QuizExplainBeats.choices - 0.3, QuizExplainBeats.choices)),
                  note: 0,
                ),
              ),
              SizedBox(width: 8 * g.s),
              Expanded(
                child: _TeamCard(
                  s: g.s,
                  name: QuizStrings.teamTwo,
                  color: AppColors.teal,
                  active: pass,
                  chip: pass,
                  score: 10 * stolen,
                  plus: stolenFlash,
                  crossed: 0,
                  note: _at(QuizExplainBeats.half + 0.5, QuizExplainBeats.half + 0.9),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------- host

  /// The host, in the slot the board screen gives him.
  ///
  /// Drawn through [HostFigure] and told what to do through [CharacterBeat], so
  /// the figure that lands under this animation is whatever the character lane
  /// delivers: nothing here knows what he looks like. He waits while the board
  /// deals, takes the loss when the ✗ lands, and takes the win when the half
  /// crosses over.
  Widget _host(_Geometry g) {
    final double enter = _at(0.05, 0.7, curve: AppMotion.emphasized);
    if (enter <= 0) {
      return const SizedBox.shrink();
    }
    final bool lost = _during(QuizExplainBeats.wrong, QuizExplainBeats.half + 0.2, edge: 0.25) > 0.35;
    final bool won = _during(QuizExplainBeats.half + 0.4, QuizExplainBeats.choices - 0.2, edge: 0.3) > 0.35;
    final CharacterBeat beat = lost
        ? CharacterBeat.loss
        : (won ? CharacterBeat.win : CharacterBeat.waiting);
    return Positioned(
      left: g.gutter,
      top: g.teamTop,
      child: Opacity(
        opacity: enter,
        child: HostFigure(beat: beat, height: g.hostH),
      ),
    );
  }

  // --------------------------------------------------------------- columns

  /// «سهل / وسط / صعب» over the three price columns, each named and lit on its
  /// own word. The board itself carries no header, so this is the one thing the
  /// explanation adds: without it a column is a column, with it a column is a
  /// price.
  Widget _columns(_Geometry g) {
    final double enter = _at(QuizExplainBeats.rows, QuizExplainBeats.rows + 0.5, curve: AppMotion.emphasized);
    if (enter <= 0) {
      return const SizedBox.shrink();
    }
    const List<double> onsets = <double>[
      QuizExplainBeats.easy,
      QuizExplainBeats.medium,
      QuizExplainBeats.hard,
    ];
    return Positioned(
      // The tile columns sit on the physical left of the label column, so the
      // heads do too: right is where the label is, not where the gutter is.
      left: g.gutter,
      right: g.labelW + g.gutter + g.gap,
      top: g.headerTop,
      child: Opacity(
        opacity: enter * (1 - g.recede),
        child: Row(
          children: <Widget>[
            for (int column = 0; column < 3; column++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: g.gap / 2),
                  child: _ColumnHead(
                    s: g.s,
                    label: QuizStrings.tierShort[column],
                    points: QuizExplainBeats.columnPoints[column],
                    lit: _at(onsets[column], onsets[column] + 0.4),
                    accent: accent,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ board

  /// Seven category rows, each with its icon, its name and its three prices: the
  /// board screen's own grid.
  Widget _board(_Geometry g) {
    return Positioned(
      key: const Key('quiz.explain.board'),
      left: g.gutter,
      right: g.gutter,
      top: g.boardTop,
      height: g.boardH,
      child: Transform.scale(
        scale: g.boardScale,
        alignment: Alignment.topCenter,
        child: Column(
          children: <Widget>[
            for (int row = 0; row < _categories.length; row++)
            Padding(
              padding: EdgeInsets.only(bottom: row == _categories.length - 1 ? 0 : g.gap),
              child: SizedBox(
                height: g.rowH,
                child: _BoardRow(
                  s: g.s,
                  g: g,
                  row: row,
                  name: _categories[row],
                  land: _at(
                    QuizExplainBeats.deal + 0.09 * row,
                    QuizExplainBeats.deal + 0.09 * row + 0.34,
                    curve: AppMotion.emphasized,
                  ),
                  // Each column is worth its own light: the numerals come up to
                  // full when the column is named, and stay legible before it.
                  columnLight: <double>[
                    _at(QuizExplainBeats.easy, QuizExplainBeats.easy + 0.4),
                    _at(QuizExplainBeats.medium, QuizExplainBeats.medium + 0.4),
                    _at(QuizExplainBeats.hard, QuizExplainBeats.hard + 0.4),
                  ],
                  accent: accent,
                  // The cell the piece lifts out goes once it has left.
                  holeColumn: row == _heroRow
                      ? (seconds < QuizExplainBeats.choices ? _stealColumn : _choicesColumn)
                      : -1,
                  hole: row == _heroRow
                      ? _at(QuizExplainBeats.wrong - 0.5, QuizExplainBeats.wrong - 0.3) *
                          (1 - _at(QuizExplainBeats.choices - 0.4, QuizExplainBeats.choices - 0.2))
                      : 0,
                  // One value, one clock: the board dims on the same recession
                  // the veil, the price heads and the marker read. A second max
                  // computed here was a second dimming mechanism.
                  dim: 0.34 * g.recede,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The veil the question card opens on.
  ///
  /// Its own layer, between the board and the card, because a card that is
  /// merely drawn later in the same stack still lets the board's glazes read
  /// through it: the board has to go back, not be looked through.
  Widget _veil(_Geometry g) {
    if (g.recede <= 0) {
      return const SizedBox.shrink();
    }
    return Positioned.fill(
      child: IgnorePointer(
        child: ColoredBox(color: AppColors.ink.withValues(alpha: 0.34 * g.recede)),
      ),
    );
  }

  // ---------------------------------------------------------- question card

  /// The card the tile is opened on, rising over the board.
  Widget _questionPanel(_Geometry g) {
    // The card exists while something is on it, and not between the two tiles:
    // an empty card in the middle of the frame is a plate doing nothing, and the
    // first tile has left the frame by the time the second one is lifted.
    // The card arrives with the tile that lands on it, not a tenth of a second
    // before: opening at wrong-0.6 while the tile lifts from wrong-0.5 put an
    // empty card on the frame for 0.1 s, which the focus-window guard catches as
    // 0% of the card holding anything.
    // The card's life is the tile's life. Its exit used to be `half + 0.55`
    // (12.73) while the first tile's exit was `choices - 0.45` (13.79), so for
    // 1.06 s the piece showed a tile sliding away with no card behind it - the
    // card's own exit translate carried it 48 px down and off, and the tile stood
    // alone. Two exits for one subject will always be on screen without its
    // container for the difference between them.
    // A container is never on screen without its content. The card used to open
    // at `wrong - 0.5`, the moment the tile started to fly, so for a second the
    // frame held an open card with nothing in it while the tile was still in the
    // air. It now opens where the tile's lift finishes (`wrong - 0.05` is 9.89:
    // the lift runs wrong-0.5 .. wrong-0.05) and fades in over 0.15 s: the tile lands, and the card materialises around it. Same
    // rule as the exit, which now leaves with the tile: one subject, one clock,
    // both ends.
    final double first = _at(QuizExplainBeats.wrong - 0.05, QuizExplainBeats.wrong + 0.10, curve: AppMotion.emphasized) *
        (1 - _at(QuizExplainBeats.choices - 0.45, QuizExplainBeats.choices - 0.15));
    // The card arrives with what it holds, not before. It used to open at
    // «والاختيارات» - a second and a half before the first answer plate flips
    // up - and since it has no children of its own it sat there as an empty
    // card: 29% of the frame with nothing in it for 2.0 s, the only real void in
    // the clip. Gating it on the plates means the card and its content arrive
    // together, which is what the comment above always claimed.
    final double second = _at(QuizExplainBeats.plates + 0.05, QuizExplainBeats.plates + 0.30, curve: AppMotion.emphasized);
    final double appear = math.max(first, second);
    if (appear <= 0) {
      return const SizedBox.shrink();
    }
    // The card hugs what it holds. With the tile in it that is the tile; once
    // the tile has left and only the four answer plates are on it, the card
    // shrinks to the plates and the label above them. It used to keep the full
    // tile-sized height to the end of the clip, so for the last second and a
    // half a player saw a big box with a row of buttons at the bottom of it.
    final bool platesPhase = seconds >= QuizExplainBeats.choices;
    // In the tile phase the card's top hugs the tile too. It used to sit at
    // `panelTop`, 50 s above the tile's own top, holding a band of card that
    // carried nothing until the medal arrived - 46% of the card was air, which
    // the focus-window guard measures as a fill of 54.2%.
    assert(
      _cardRise < _cardMargin,
      'the card rise ($_cardRise) must be smaller than the margin it keeps over '
      'its content ($_cardMargin), or the card slides out from under the tile it '
      'holds at one end of its life',
    );
    final double cardTop =
        platesPhase ? g.platesTop - 44 * g.s : g.focusRect.top - _cardMargin * g.s;
    // The bottom edge lands on a grid boundary. Sized to the plates alone it
    // fell across the middle of the next row of tiles, so a sliver of a cell and
    // half a category name showed under the card's edge - a large empty box
    // traded for a cut-off row, which is the more obvious defect of the two. The
    // card now runs to the next row boundary, so every row behind it is either
    // fully covered or fully visible and nothing is sliced.
    double cardBottom = platesPhase ? g.platesTop + 84 * g.s : g.focusRect.bottom + 12 * g.s;
    if (platesPhase) {
      // Every boundary on THIS board, and the edge lands on the row's bottom
      // rather than the next row's top. The loop came across as `row < 4`, which
      // reaches the next boundary on a three-row board and stops short on a
      // seven-row one: the card's bottom landed at 663.9, inside row 5
      // (619.6..691.1) and 27 px above its bottom, cutting 44 px off the «ألغاز»
      // row. Snapping to the next row's top instead would slice the plates.
      double snapped = g.boardTop + _categories.length * (g.rowH + g.gap) - g.gap;
      for (int row = 0; row < _categories.length; row++) {
        final double top = g.boardTop + row * (g.rowH + g.gap);
        if (top >= cardBottom - 1) {
          snapped = top - g.gap;
          break;
        }
      }
      cardBottom = snapped;
    }
    // The card is a plate, not a slab. On the family's tablet the frame is 1.6:1
    // and the piece is portrait-shaped, so a card running gutter to gutter was
    // 1256 px wide and 180 tall - a letterbox strip with a tile floating in it.
    // Capping the width against its own height leaves the portrait frame
    // untouched (it is already narrower than the cap) and centres the plate on
    // the wide one.
    final double cardH = cardBottom - cardTop;
    // The card hugs what it holds, in width as well as height. While the tile is
    // the only thing on it, a card at the frame's full width is a wide dark strip
    // with one object in it and air on both sides - the same defect the height
    // had before it was gated on the plates. Once the four answer plates are on
    // it, it needs the width they need.
    final double cardW = platesPhase
        ? math.min(g.w - g.gutter * 2, cardH * 3.2)
        : math.min(g.w - g.gutter * 2, g.focusRect.width + 56 * g.s);
    return Positioned(
      left: (g.w - cardW) / 2,
      width: cardW,
      top: cardTop,
      height: cardH,
      child: Opacity(
        opacity: appear,
        child: Transform.translate(
          offset: Offset(0, _cardRise * g.s * (1 - appear)),
          child: Container(
            // Named so a guard can measure the card itself and not only the
            // frame it sits in: on a focus beat the composition gives the frame
            // to the plate, and what has to be full is the plate.
            key: const Key('quiz.explain.card'),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.hairlineStrong),
              boxShadow: AppShadows.raised,
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ focus

  /// The tile the shot is about, and everything that happens to it.
  ///
  /// Two of them, one per rule, and each starts at ٢٠ because each starts from a
  /// fresh question. The first one keeps its ٢٠: a wrong answer does not destroy
  /// the question, it opens it to the other team at half. What travels is the
  /// half itself, a chip cut out of the tile that lands on the second team's
  /// card. The second tile is the one the choices lifeline halves.
  Widget _focus(_Geometry g) {
    final bool first = seconds < QuizExplainBeats.choices;
    final int column = first ? _stealColumn : _choicesColumn;
    final double liftFrom = first ? QuizExplainBeats.wrong - 0.5 : QuizExplainBeats.halveQuestion - 0.85;
    // Spring, not easeOutQuint: the tile has to arrive and settle. An eased
    // lift stops dead at its landing point, which is what made every move in
    // the piece start at full speed and finish with nothing.
    final double lift = _spring(liftFrom, liftFrom + 0.45);
    if (lift <= 0) {
      return const SizedBox.shrink();
    }

    // The first tile goes when the answers open; the second stays, because it is
    // the last thing said.
    final double away = first ? _at(QuizExplainBeats.choices - 0.45, QuizExplainBeats.choices - 0.15) : 0;
    final double roll = first
        ? 0
        : _at(QuizExplainBeats.halveQuestion, QuizExplainBeats.halveQuestion + QuizExplainBeats.roll, curve: AppMotion.emphasized);

    final Rect source = g.scaledTileRect(_heroRow, column);
    final Rect middle = g.focusRect;
    final Rect rect = Rect.lerp(source, middle, lift)!;

    // The half: out of the tile, across the frame, under the card it belongs to.
    final double out = _at(QuizExplainBeats.steal, QuizExplainBeats.steal + 1.05, curve: Curves.easeInOutCubic);
    final Rect card = g.teamCardRect(1);
    final Rect from = Rect.fromCenter(center: middle.center, width: 46 * g.s, height: 26 * g.s);
    final Rect to = Rect.fromCenter(
      center: Offset(card.center.dx, card.bottom + 13 * g.s),
      width: 88 * g.s,
      height: 26 * g.s,
    );
    final Rect chip = Rect.lerp(from, to, out)!;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned.fromRect(
          rect: rect,
          child: Opacity(
            opacity: (lift * (1 - away)).clamp(0.0, 1.0),
            child: _FocusTile(
              key: const Key('quiz.explain.focus'),
              s: g.s,
              roll: roll,
              from: arabicDigits(first ? '20' : '30'),
              to: arabicDigits(first ? '20' : '15'),
              cross: 0,
              accent: accent,
            ),
          ),
        ),
        if (first)
          Positioned.fromRect(
            rect: chip,
            child: Opacity(
              opacity: _at(QuizExplainBeats.steal - 0.15, QuizExplainBeats.steal + 0.15),
              child: Center(child: _StealChip(s: g.s)),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------- choices

  /// The choices lifeline: the medal, the four answer plates, and the question's
  /// number halving above them.
  Widget _choices(_Geometry g) {
    final double medal = _at(QuizExplainBeats.choices, QuizExplainBeats.choices + 0.45, curve: AppMotion.emphasized);
    if (medal <= 0) {
      return const SizedBox.shrink();
    }
    final double row = g.platesTop;
    final double plateW = (g.w - g.gutter * 2 - 3 * 7 * g.s) / 4;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned(
          top: g.medalTop,
          left: 0,
          right: 0,
          child: Center(
            child: Transform.translate(
              offset: Offset(0, 16 * g.s * (1 - medal)),
              child: Opacity(
                opacity: medal,
                child: _Medal(
                  s: g.s,
                  accent: accent,
                  lit: _at(QuizExplainBeats.halveQuestion, QuizExplainBeats.halveQuestion + 0.3),
                ),
              ),
            ),
          ),
        ),
        for (int i = 0; i < 4; i++)
          Positioned(
            top: row,
            right: g.gutter + i * (plateW + 7 * g.s),
            child: _ChoicePlate(
              width: plateW,
              s: g.s,
              index: i,
              // Each plate flips up on its own beat, a tenth of a second apart:
              // a hand dealing four cards, not a row appearing.
              open: _at(
                QuizExplainBeats.plates + 0.10 * i,
                QuizExplainBeats.plates + 0.10 * i + 0.32,
                curve: AppMotion.emphasized,
              ),
            ),
          ),
        // The half, written on the question itself once it has rolled.
        Positioned(
          top: g.focusRect.top - 6 * g.s,
          right: g.focusRect.left - 22 * g.s,
          child: Opacity(
            opacity: _at(QuizExplainBeats.halveQuestion + 0.20, QuizExplainBeats.halveQuestion + 0.45),
            child: _HalfChip(s: g.s, accent: accent),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- caption

  /// The words, always: a muted phone and a deaf player get the explanation as
  /// text, and the title says which mode is being explained.
  Widget _caption(_Geometry g) {
    return Positioned(
      left: g.gutter,
      right: g.gutter,
      bottom: g.captionBottom,
      child: Container(
        key: const Key('quiz.explain.caption'),
        padding: EdgeInsets.fromLTRB(14 * g.s, 10 * g.s, 14 * g.s, 12 * g.s),
        decoration: BoxDecoration(
          color: AppColors.ink.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 6 * g.s,
                  height: 6 * g.s,
                  decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                ),
                SizedBox(width: 6 * g.s),
                Text(
                  title,
                  style: AppTypography.textTheme.labelSmall?.copyWith(
                    fontSize: AppTypeSize.tinyPlus * g.s,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ],
            ),
            SizedBox(height: 4 * g.s),
            // No cross-fade: a subtitle that dissolves through its own next line
            // is two sentences on top of each other for a quarter of a second,
            // which is what a capture of it looked like. It changes on the word.
            // Two lines reserved: at 694 every clause fits one line and the
            // captures cannot show it, but at 320 the longest two wrap and a
            // card that grows and shrinks pumps the whole frame.
            SizedBox(
              height: 38 * g.s,
              child: Text(
                sentence,
                key: ValueKey<int>(sentenceIndex),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: AppTypography.textTheme.bodyMedium?.copyWith(
                  fontSize: AppTypeSize.small * g.s,
                  height: 1.45,
                  color: AppColors.cream,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The frame's measurements, in one place: every widget asks for a rect instead
/// of recomputing one, so the board, the lifted tile and the team cards cannot
/// drift apart.
class _Geometry {
  _Geometry({required this.w, required this.h, required this.s, this.recede = 0});

  final double w;
  final double h;
  final double s;

  /// 0 while the board is the subject, 1 while a question is open on top of it.
  ///
  /// The app does the same thing: opening a question replaces the board with the
  /// question screen. Here the board does not disappear, it steps back - scaled
  /// about its top edge and faded - so the lifted tile and the answers have the
  /// room the board was using.
  final double recede;

  double get boardScale => 1;

  double get gutter => 12 * s;
  double get gap => 5 * s;
  double get teamTop => 14 * s;
  double get teamH => 88 * s;

  /// The host, at the height the board screen draws him and at the end of the
  /// header row where it puts him. The row is as tall as he is, so his feet land
  /// on the header's own line instead of on the grid.
  double get hostH => 160 * s;
  double get hostW => HostFigure.boxOf(hostH).width;

  /// Where the two cards start, leaving the host his slot at the row's end.
  double get cardsLeft => gutter + hostW + 8 * s;

  /// The price heads sit just above the grid and below the host's feet, so
  /// nothing stands in front of anything.
  double get headerTop => boardTop - 28 * s;
  double get headerH => 22 * s;
  double get boardTop => teamTop + hostH + 36 * s;
  /// The first row of tiles. Ported with the card fix: the card's bottom edge
  /// lands on this grid so it never slices a row in half.
  double get gridTop => boardTop + headerH + gap;
  double get labelW => 92 * s;

  /// The board takes every row the caption does not need.
  ///
  /// It used to be `h * 0.965 - 86 * s - boardTop - 10 * s`: a guessed
  /// reservation that was 57 px larger than the caption actually is, so the last
  /// row of the board ended 65 px above the caption's card and the stage was
  /// taller than what it held. The board now stops one gap above the caption's
  /// own top edge, and both numbers come from the tokens the caption draws with
  /// rather than from a guess.
  double get boardH => (h - captionBottom - captionH - gap - boardTop).clamp(200.0, h);

  /// The caption's bottom margin and its own height: its padding, the title row
  /// and the two lines it reserves. Measured against the drawn card at 412x915
  /// this is within 2 px, and it moves with `s` the way the card does.
  double get captionBottom => 10 * s;
  double get captionH => 100 * s;
  double get rowH => (boardH - gap * (_categories.length - 1)) / _categories.length;
  // Three tiles and three gaps: one between the label and the first tile,
  // then one between each pair. The count is what keeps the row inside the
  // board instead of overflowing by exactly one gap.
  double get tileW => (w - gutter * 2 - labelW - gap * 3) / 3;

  /// Where a cell sits while the board is at rest.
  Rect tileRect(int row, int column) {
    final double left = w - gutter - labelW - gap - (column + 1) * tileW - column * gap;
    return Rect.fromLTWH(left, boardTop + row * (rowH + gap), tileW, rowH);
  }

  /// The same cell on screen, after the board's step back: the transform is a
  /// scale about the board's top centre, and the lifted tile has to leave from
  /// the cell the player can actually see.
  Rect scaledTileRect(int row, int column) {
    final Rect cell = tileRect(row, column);
    final double cx = gutter + (w - gutter * 2) / 2;
    double mapX(double x) => cx + (x - cx) * boardScale;
    double mapY(double y) => boardTop + (y - boardTop) * boardScale;
    return Rect.fromLTRB(
      mapX(cell.left),
      mapY(cell.top),
      mapX(cell.right),
      mapY(cell.bottom),
    );
  }

  /// Where the lifted tile lives while it is the subject: centred, above the
  /// answer plates, big enough to read its number across a table.
  Rect get focusRect {
    final double size = math.min(w * 0.46, h * 0.19);
    return Rect.fromLTWH((w - size) / 2, panelTop + 50 * s, size, size);
  }

  /// The question card the piece opens over the board, the way the game opens
  /// one: a plate on the table, with the medal, the number and the answers on
  /// it, instead of three objects floating over the board's own tiles.
  double get panelTop => h * 0.375;

  /// Two heights: a card that hugs the tile while the tile is the only thing on
  /// it, and the full card once the answers are open. A card with one object in
  /// it and a third of the screen of nothing under it is a plate doing nothing.
  double panelHFor(double answers) => h * (0.255 + 0.105 * answers);

  /// The medal sits above the tile, the four answer plates below it: three
  /// stacked bands that fill the card.
  double get medalTop => panelTop + 12 * s;
  double get platesTop => focusRect.bottom + 16 * s;

  /// The rect of a team card, in the order they are drawn (first on the right,
  /// because the page is RTL).
  Rect teamCardRect(int index) {
    final double cardW = (w - gutter * 2 - 8 * s) / 2;
    final double left = index == 0 ? w - gutter - cardW : gutter;
    return Rect.fromLTWH(left, teamTop, cardW, teamH);
  }
}

// ---------------------------------------------------------------------------
// The pieces. Each one is an object of the board screen; the stage above decides
// where it is and when it moves.
// ---------------------------------------------------------------------------

/// One team: its colour, its score, the word «دور» when it is its turn, and the
/// two marks the piece needs (a cross when it answers wrong, the safe-challenge
/// note when the other team's half arrives).
class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.s,
    required this.name,
    required this.color,
    required this.active,
    required this.chip,
    required this.score,
    required this.plus,
    required this.crossed,
    required this.note,
  });

  final double s;
  final String name;
  final Color color;

  /// 1 when it is this team's turn.
  final double active;

  /// The «دور» chip's own fade, so the turn can be handed over mid-frame.
  final double chip;

  /// The team's points, counting up as they are won.
  final double score;

  /// 1 just after the points landed, so the number gets a lift.
  final double plus;

  /// 1 while the team's answer is marked wrong.
  final double crossed;

  /// 1 while the safe-challenge note is on the card.
  final double note;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 88 * s,
      padding: EdgeInsets.symmetric(horizontal: 10 * s, vertical: 7 * s),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.10 + 0.16 * active), AppColors.surface),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: crossed > 0.2
              ? AppColors.danger.withValues(alpha: 0.4 + 0.5 * crossed)
              : (active > 0.5 ? color.withValues(alpha: 0.85) : AppColors.hairlineStrong),
        ),
        boxShadow: <BoxShadow>[
          if (active > 0.05)
            BoxShadow(color: color.withValues(alpha: 0.25 * active), blurRadius: 18 * s),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 7 * s,
                    height: 7 * s,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: <BoxShadow>[
                        BoxShadow(color: color.withValues(alpha: 0.9), blurRadius: 8 * s),
                      ],
                    ),
                  ),
                  SizedBox(width: 6 * s),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.textTheme.labelLarge?.copyWith(
                        fontSize: AppTypeSize.microPlus * s,
                        fontWeight: FontWeight.w800,
                        color: AppColors.cream,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 2 * s),
              // The score is the app's own: the real bar prints it, and a board
              // that teaches ١٠ / ٢٠ / ٣٠ has to show a point landing. The noun
              // rides with it because a score of nothing is a lone ٠, and Cairo
              // draws that as a dot.
              Row(
                children: <Widget>[
                  // A score of nothing draws nothing: the label says what the
                  // number is, and Cairo's ٠ is a dot that would do no work.
                  if (score >= 0.5) ...<Widget>[
                    Text(
                      arabicDigits('${score.round()}'),
                      style: AppTypography.textTheme.headlineMedium?.copyWith(
                        fontSize: AppTypeSize.points * s * (1 + 0.10 * plus),
                        height: 1.0,
                        fontWeight: FontWeight.w800,
                        color: plus > 0.05 ? AppColors.brassSoft : AppColors.cream,
                      ),
                    ),
                    SizedBox(width: 3 * s),
                    Text(
                      QuizStrings.pointWord,
                      style: AppTypography.textTheme.labelSmall?.copyWith(
                        fontSize: AppTypeSize.micro * s,
                        fontWeight: FontWeight.w700,
                        color: AppColors.creamMuted,
                      ),
                    ),
                    SizedBox(width: 6 * s),
                  ],
                  Expanded(
                    child: Opacity(
                      opacity: chip.clamp(0.0, 1.0),
                      child: Text(
                        QuizStrings.yourTurn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.textTheme.labelSmall?.copyWith(
                          fontSize: AppTypeSize.micro * s,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // The rule the voice is speaking, on the card that gets the half:
              // a challenge missed costs nothing.
              Opacity(
                opacity: note.clamp(0.0, 1.0),
                // Two lines: the rule has to be readable in full on a card this
                // narrow, and a truncated sentence in the one place a rule is
                // being explained reads as a broken screen.
                child: Text(
                  QuizStrings.challengeSafe,
                  maxLines: 2,
                  style: AppTypography.textTheme.labelSmall?.copyWith(
                    fontSize: AppTypeSize.micro * s,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
          // The mark is its own square badge at the card's trailing edge, not a
          // cross painted over the whole card: the card is twice as wide as it
          // is tall, so a cross drawn across it collapsed into a horizontal bar
          // straight through «نقطة», which read as a struck-out score.
          if (crossed > 0.02)
            Positioned(
              left: 4 * s,
              top: 4 * s,
              width: 22 * s,
              height: 22 * s,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.18 * crossed),
                    borderRadius: BorderRadius.circular(6 * s),
                  ),
                  child: CustomPaint(
                    painter: _CrossPainter(progress: crossed, color: AppColors.danger),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A price column's head: its name, and what a question in it is worth.
class _ColumnHead extends StatelessWidget {
  const _ColumnHead({
    required this.s,
    required this.label,
    required this.points,
    required this.lit,
    required this.accent,
  });

  final double s;
  final String label;
  final int points;
  final double lit;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22 * s,
      decoration: BoxDecoration(
        color: Color.alphaBlend(accent.withValues(alpha: 0.10 + 0.20 * lit), AppColors.surface),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: accent.withValues(alpha: 0.25 + 0.65 * lit)),
      ),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: AppTypography.textTheme.labelSmall?.copyWith(
            fontSize: AppTypeSize.microPlus * s,
            fontWeight: FontWeight.w800,
            color: lit > 0.4 ? AppColors.cream : AppColors.creamDim,
          ),
        ),
      ),
    );
  }
}

/// One category row of the board: the icon and the name on the right, then the
/// three prices.
class _BoardRow extends StatelessWidget {
  const _BoardRow({
    required this.s,
    required this.g,
    required this.row,
    required this.name,
    required this.land,
    required this.columnLight,
    required this.accent,
    required this.holeColumn,
    required this.hole,
    required this.dim,
  });

  final double s;
  final _Geometry g;
  final int row;
  final String name;
  final double land;
  final List<double> columnLight;
  final Color accent;
  final int holeColumn;
  final double hole;
  final double dim;

  @override
  Widget build(BuildContext context) {
    final IconData icon = QuizCategoryStyle.of(name).icon;
    return Opacity(
      opacity: (land * (1 - dim)).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, -18 * s * (1 - land)),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: g.labelW,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Icon(icon, size: 17 * s, color: AppColors.brass),
                  SizedBox(height: 2 * s),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: AppTypography.textTheme.labelSmall?.copyWith(
                      fontSize: AppTypography.tileLabelSize * s,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      color: AppColors.creamDim,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: g.gap),
            for (int column = 0; column < 3; column++)
              Padding(
                padding: EdgeInsets.only(left: column == 2 ? 0 : g.gap),
                child: SizedBox(
                  width: g.tileW,
                  height: g.rowH,
                  child: _Cell(
                    s: s,
                    height: g.rowH,
                    points: QuizExplainBeats.columnPoints[column],
                    land: land,
                    light: columnLight[column],
                    accent: accent,
                    hidden: column == holeColumn ? hole : 0,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One cell: the glaze of its column, the price stamped in it, and the light a
/// named column gets.
class _Cell extends StatelessWidget {
  const _Cell({
    required this.s,
    required this.height,
    required this.points,
    required this.land,
    required this.light,
    required this.accent,
    required this.hidden,
  });

  final double s;
  final double height;
  final int points;
  final double land;
  final double light;
  final Color accent;
  final double hidden;

  static const List<Color> _glaze = <Color>[
    AppColors.glazeLight,
    AppColors.glazeMid,
    AppColors.glazeDeep,
  ];

  @override
  Widget build(BuildContext context) {
    final Color glaze = _glaze[(points ~/ 10 - 1).clamp(0, 2)];
    return Opacity(
      opacity: (1 - hidden).clamp(0.0, 1.0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color.lerp(glaze, AppColors.cream, 0.10 + 0.08 * light)!,
              glaze,
              Color.lerp(glaze, AppColors.ink, 0.40 - 0.12 * light)!,
            ],
            stops: const <double>[0, 0.55, 1],
          ),
          border: Border.all(
            color: light > 0.15
                ? Color.lerp(AppColors.hairlineStrong, accent.withValues(alpha: 0.9), light)!
                : AppColors.hairlineStrong,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(color: AppColors.shadow, blurRadius: 8 * s, offset: Offset(0, 3 * s)),
            if (light > 0.05)
              BoxShadow(color: accent.withValues(alpha: 0.20 * light), blurRadius: 16 * s),
          ],
        ),
        child: Container(
          margin: EdgeInsets.all(3 * s),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.sm - 4),
            border: Border.all(color: AppColors.creamWash),
          ),
          child: Center(
            child: Text(
              arabicDigits('$points'),
              style: AppTypography.textTheme.labelLarge?.copyWith(
                fontSize: height * 0.44,
                height: 1.0,
                fontWeight: FontWeight.w800,
                color: light > 0.4 ? AppColors.cream : AppColors.creamDim,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tile the shot is about: bigger, brighter, carrying a number that rolls.
class _FocusTile extends StatelessWidget {
  const _FocusTile({
    super.key,
    required this.s,
    required this.roll,
    required this.from,
    required this.to,
    required this.cross,
    required this.accent,
  });

  final double s;
  final double roll;
  final String from;
  final String to;
  final double cross;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color.lerp(AppColors.glazeMid, AppColors.cream, 0.16)!,
            AppColors.glazeMid,
            Color.lerp(AppColors.glazeMid, AppColors.ink, 0.42)!,
          ],
          stops: const <double>[0, 0.55, 1],
        ),
        border: Border.all(
          color: cross > 0.2
              ? AppColors.danger.withValues(alpha: 0.5 + 0.4 * cross)
              : accent.withValues(alpha: 0.65),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppColors.shadow, blurRadius: 30 * s, offset: Offset(0, 16 * s)),
          BoxShadow(color: accent.withValues(alpha: 0.18), blurRadius: 34 * s),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Container(
            margin: EdgeInsets.all(5 * s),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.creamWash),
            ),
          ),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) => _NumberRoll(
              from: from,
              to: to,
              t: roll,
              fontSize: math.min(box.maxWidth, box.maxHeight) * 0.40,
            ),
          ),
          if (cross > 0.02)
            Positioned.fill(
              child: CustomPaint(
                painter: _CrossPainter(progress: cross, color: AppColors.danger),
              ),
            ),
        ],
      ),
    );
  }
}

/// Two numerals, one sliding up out of the other. The halving is a mechanism,
/// not a fade: the digits move, so the eye can follow which way the number went.
class _NumberRoll extends StatelessWidget {
  const _NumberRoll({required this.from, required this.to, required this.t, required this.fontSize});

  final String from;
  final String to;
  final double t;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = AppTypography.textTheme.labelLarge!.copyWith(
      fontSize: fontSize,
      height: 1.0,
      fontWeight: FontWeight.w800,
      color: AppColors.cream,
    );
    if (t <= 0) {
      return Text(from, style: style);
    }
    if (t >= 1) {
      return Text(to, style: style);
    }
    final double line = fontSize * 1.05;
    // Downwards. The value is going down, so the new digit arrives from above
    // and the old one leaves below it: a roll that moved up would say the number
    // went up, which is the opposite of what the beat is about.
    return ClipRect(
      child: SizedBox(
        height: line,
        width: fontSize * 1.7,
        child: Stack(
          children: <Widget>[
            Positioned(
              top: t * line,
              left: 0,
              right: 0,
              child: Center(child: Text(from, style: style)),
            ),
            Positioned(
              top: -line * (1 - t),
              left: 0,
              right: 0,
              child: Center(child: Text(to, style: style)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The ✗ on a wrong answer, drawn rather than typed: two strokes with round
/// caps, so it reads as a mark somebody made on the tile.
class _CrossPainter extends CustomPainter {
  const _CrossPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double inset = size.width * 0.29;
    final Offset a = Offset(inset, inset);
    final Offset b = Offset(size.width - inset, size.height - inset);
    final Paint paint = Paint()
      ..color = color.withValues(alpha: 0.92)
      ..strokeWidth = size.width * 0.048
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    // One stroke then the other, so it lands like a pen.
    final double first = (progress * 2).clamp(0.0, 1.0);
    final double second = ((progress - 0.5) * 2).clamp(0.0, 1.0);
    if (first > 0) {
      canvas.drawLine(a, Offset(a.dx + (b.dx - a.dx) * first, a.dy + (b.dy - a.dy) * first), paint);
    }
    if (second > 0) {
      canvas.drawLine(
        Offset(b.dx, a.dy),
        Offset(b.dx + (a.dx - b.dx) * second, a.dy + (b.dy - a.dy) * second),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CrossPainter old) => old.progress != progress || old.color != color;
}

/// «تحدي»: the word the board puts on a stolen question, with the half it is
/// worth.
class _StealChip extends StatelessWidget {
  const _StealChip({required this.s});

  final double s;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10 * s, vertical: 5 * s),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.brass.withValues(alpha: 0.75)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppColors.brass.withValues(alpha: 0.25), blurRadius: 16 * s),
        ],
      ),
      child: Text(
        '${QuizStrings.challengeBadge} · ${arabicDigits('10')}',
        style: AppTypography.textTheme.labelSmall?.copyWith(
          fontSize: AppTypeSize.tiny * s,
          fontWeight: FontWeight.w800,
          color: AppColors.brassSoft,
        ),
      ),
    );
  }
}

/// The choices lifeline's medal, in the mode's accent.
class _Medal extends StatelessWidget {
  const _Medal({required this.s, required this.accent, required this.lit});

  final double s;
  final Color accent;
  final double lit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 6 * s),
      decoration: BoxDecoration(
        color: Color.alphaBlend(accent.withValues(alpha: 0.18), AppColors.surface),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: accent.withValues(alpha: 0.7 + 0.3 * lit)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: accent.withValues(alpha: 0.22 + 0.2 * lit), blurRadius: 20 * s),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.filter_alt_rounded, size: 15 * s, color: accent),
          SizedBox(width: 6 * s),
          Text(
            QuizStrings.lfChoices,
            style: AppTypography.textTheme.labelSmall?.copyWith(
              fontSize: AppTypeSize.tinyPlus * s,
              fontWeight: FontWeight.w800,
              color: AppColors.cream,
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the four answers the lifeline opens: a plate that flips up from below
/// on its own beat.
class _ChoicePlate extends StatelessWidget {
  const _ChoicePlate({required this.width, required this.s, required this.index, required this.open});

  final double width;
  final double s;
  final int index;
  final double open;

  static const List<String> _letters = <String>['أ', 'ب', 'ج', 'د'];

  /// One line of an answer's ink, at a width a real answer would take.
  Widget _rule(double share) {
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: share,
      child: Container(
        height: 3 * s,
        decoration: BoxDecoration(
          color: AppColors.hairlineStrong,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: open.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, 24 * s * (1 - open)),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0016)
            ..rotateX((1 - open) * 1.15),
          child: Container(
            width: width,
            height: 72 * s,
            padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 8 * s),
            decoration: BoxDecoration(
              color: AppColors.surfaceRaised,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.hairlineStrong),
              boxShadow: <BoxShadow>[
                BoxShadow(color: AppColors.shadow, blurRadius: 10 * s, offset: Offset(0, 4 * s)),
              ],
            ),
            // A letter in its own chip, then two rules the width of a short
            // answer: an answer plate the family recognises, without the
            // explanation inventing a question to put on it.
            child: Row(
              children: <Widget>[
                Container(
                  width: 18 * s,
                  height: 18 * s,
                  decoration: BoxDecoration(
                    color: AppColors.brassWash,
                    borderRadius: BorderRadius.circular(5 * s),
                    border: Border.all(color: AppColors.brass.withValues(alpha: 0.45)),
                  ),
                  child: Center(
                    child: Text(
                      _letters[index],
                      style: AppTypography.textTheme.labelSmall?.copyWith(
                        fontSize: AppTypeSize.tiny * s,
                        height: 1.0,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brassSoft,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 6 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      _rule(1),
                      SizedBox(height: 6 * s),
                      _rule(0.62),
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
}

/// «×½», stamped on the question once the lifeline has halved it.
class _HalfChip extends StatelessWidget {
  const _HalfChip({required this.s, required this.accent});

  final double s;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9 * s, vertical: 4 * s),
      decoration: BoxDecoration(
        color: Color.alphaBlend(accent.withValues(alpha: 0.22), AppColors.surface),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: accent.withValues(alpha: 0.85)),
      ),
      child: Text(
        '×${arabicDigits('1')}/${arabicDigits('2')}',
        style: AppTypography.textTheme.labelSmall?.copyWith(
          fontSize: AppTypeSize.tiny * s,
          fontWeight: FontWeight.w800,
          color: AppColors.cream,
        ),
      ),
    );
  }
}
