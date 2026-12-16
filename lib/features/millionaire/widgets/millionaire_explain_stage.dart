import 'dart:math' as math;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/mode_explain_page.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_rail.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_medal_row.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_studio_bands.dart';
import 'package:material_ui/material_ui.dart';

/// The ladder explaining itself: the visual body of «مسابقات المليونير»'s
/// explanation.
///
/// Every time below is a word in `assets/audio/explain_millionaire.wav`,
/// measured off the clip. The stage is the mode's own play screen: the ladder
/// rail down the side, the studio behind it, the four lifeline medals along the
/// bottom. The piece is shot rather than cut: one light, and a camera that
/// follows it up the ladder and then lets it fall.
///
///  * the studio wakes, then the light runs up all fifteen rungs from ١٠٠ on
///    «من مئة جنيه» to ١٬٠٠٠٬٠٠٠ on «إلى مليون», and the studio bands brighten
///    with it, because that is what they do in the mode;
///  * the four lifelines drop in on «وأربع وسائل مساعدة»;
///  * the three safe stations light one at a time on the three words that name
///    them, ٥, ١٠, ١٥, and then hold through the second of silence he left before
///    his last line, with the camera pulling back so all three read at once;
///  * the run falls from ١٢ to ١٠, the highest haven *below* it, and the cheque
///    that lands says ٣٢٬٠٠٠: the haven's money, not the fallen rung's. Rung ٥
///    pays nothing on a loss (`millionairePayout`), so the piece never shows a
///    fall onto it paying.
///
/// The rail and the medals are the mode's own widgets, not drawings of them.
abstract final class MillionaireExplainBeats {
  /// The clip's length. Progress is mapped onto this, so the picture keeps its
  /// timing when the phone is muted and the page falls back to its silent pace.
  static const double total = 24.40;

  /// «خمسة عشر سؤالاً» - the studio wakes.
  static const double wake = 0.21;

  /// «من مئة جنيه» - the light lands on the bottom rung.
  static const double hundred = 2.66;

  /// «إلى مليون» - the light reaches the top prize.
  static const double million = 4.29;

  /// «وأربع وسائل مساعدة» - the four medals drop.
  static const double medals = 6.72;

  /// «ثلاث محطات آمنة» - the ladder dims and the three stations appear.
  static const double havens = 9.52;

  /// «الخامس» / «والعاشر» / «والخامس عشر» - one haven each.
  static const double fifth = 11.64;
  static const double tenth = 12.72;
  static const double fifteenth = 14.01;

  /// The silence before his last line. Nothing moves but the light.
  static const double hold = 15.36;

  /// «الخطأ ينهي الجولة» - the run starts to fall.
  static const double fall = 16.30;

  /// «عند آخر محطة آمنة» - it lands on the haven, and the cheque with it.
  static const double landed = 18.09;

  /// The light climbs back to the rung the run was on when the family walked
  /// away. Without this the withdraw reuses the fall's own picture, and the
  /// piece plays as one scene: wrong answer, keep thirty-two thousand, then take
  /// the money. That sequence cannot happen in the app, and it teaches the most
  /// important rule in the mode backwards.
  static const double rewind = 20.50;

  /// The label turns before the money moves. Measured frame by frame, the money
  /// reached rung twelve at 20.63 and the label did not settle until 21.60, so
  /// for half a second the frame said «إجابة غلط · حفظت الفلوس» beside
  /// ١٢٥٬٠٠٠ - and a wrong answer at rung twelve pays thirty-two thousand. The
  /// label goes first, and the money follows it.
  static const double withdrawLabel = 20.15;

  /// «والانسحاب» - «خد المبلغ».
  static const double withdraw = 21.06;

  /// «يحفظ مالك» - the money is kept.
  static const double kept = 22.60;

  /// The rung the fall starts from, and the haven that catches it.
  static const int fallFrom = 12;
  static const int fallTo = 10;

  /// The three safe stations, in the order he names them.
  /// The stations the ladder marks as safe, taken from the rail's own
  /// predicate: `kMillionaireSafeRungs.contains(level) && !_isTop`.
  ///
  /// This used to be its own list, `[5, 10, 15]`, and the plate drew three cards
  /// - the third being ١٬٠٠٠٬٠٠٠ labelled «نقطة أمان» - while the ladder beside it
  /// drew two diamonds. One frame said two and three at the same time, and a
  /// card calling the top prize a haven tells the player the million is a
  /// fallback they can land on. The plate now carries exactly what the rail
  /// marks, so when the answer on the third haven arrives both move together and
  /// neither can drift.
  static List<int> get havenRungs => kMillionaireSafeRungs
      .where((int level) => level != kMillionaireRungCount)
      .toList(growable: false);
}

/// The caption, clause by clause: the seam's own words, split on «،» and «:»,
/// changing on the moments measured off the clip. Six lines over twenty-four
/// seconds, each one landing on the word it is about.
abstract final class MillionaireExplainCaption {
  /// «خمسة عشر سؤالاً...» 0.21, «وأربع وسائل مساعدة» 6.72, «ثلاث محطات آمنة»
  /// 9.52, «الخامس والعاشر والخامس عشر» 11.64, «الخطأ ينهي الجولة...» 16.30,
  /// «والانسحاب يحفظ مالك» 21.06.
  static const List<double> onsets = <double>[
    0.21,
    6.72,
    9.52,
    11.64,
    16.30,
    21.06,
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
Widget millionaireExplainStage(BuildContext context, ModeExplainFrame frame) {
  final double seconds = frame.progress * MillionaireExplainBeats.total;
  final List<String> clauses = MillionaireExplainCaption.clausesOf(frame.sentences);
  final int index = MillionaireExplainCaption.indexAt(seconds);
  return MillionaireExplainStage(
    seconds: seconds,
    title: frame.title,
    accent: frame.accent,
    sentence: clauses.isEmpty ? '' : clauses[index.clamp(0, clauses.length - 1)],
    sentenceIndex: index,
    reduceMotion: frame.reduceMotion,
  );
}

class MillionaireExplainStage extends StatelessWidget {
  /// The cheque's visible box, not its shadow: a shadow is light falling on the
  /// floor, and nothing can be behind it. Tests read this rect rather than
  /// re-deriving one from the grid, because a re-derived rect drifts the moment
  /// the grid moves.
  static const Key chequeBox = Key('explain.cheque.box');

  const MillionaireExplainStage({
    super.key,
    required this.seconds,
    required this.title,
    required this.accent,
    required this.sentence,
    required this.sentenceIndex,
    this.reduceMotion = false,
    this.hideHost = false,
  });

  /// Where the piece is, in seconds against [MillionaireExplainBeats.total].
  final double seconds;
  final String title;
  final Color accent;
  final String sentence;
  final int sentenceIndex;
  final bool reduceMotion;

  /// For the clearance test only: draws the piece without the host, so the test
  /// can diff two rendered frames and read his painted edge off the pixels
  /// instead of trusting his box. Nothing in the app passes it.
  final bool hideHost;

  /// A beat that overshoots: right for a drop, a lift or a scale, never for an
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

  /// The rung the light is on, as a continuous number, so the fall can travel
  /// between rungs instead of stepping and the counter can tick.
  double get _light {
    const double start = MillionaireExplainBeats.hundred;
    const double top = MillionaireExplainBeats.million;
    if (seconds <= start) {
      return kMillionaireRungCount.toDouble();
    }
    if (seconds < top + 0.9) {
      final double t = (seconds - start) / (top + 0.9 - start);
      return 1 + (kMillionaireRungCount - 1) * Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
    }
    // The hold slides it down to the rung the fall starts from. It used to sit
    // on the top rung and then blink to the twelfth in two frames, and the blink
    // was louder than the fall it was setting up - at the peak of the piece.
    // The hold is 0.94 s of a light doing nothing; this is what it does.
    if (seconds < MillionaireExplainBeats.hold) {
      return kMillionaireRungCount.toDouble();
    }
    if (seconds < MillionaireExplainBeats.fall) {
      // Ease in and out, not the emphasized curve: an easeOut carries about five
      // times the average velocity in its first frame, which is right for
      // something arriving with force and wrong for something being placed. The
      // slide was running six times faster than the fall it sets up. Only the
      // fall accelerates; everything else starts and ends at rest.
      final double slide =
          _at(MillionaireExplainBeats.hold, MillionaireExplainBeats.fall, curve: Curves.easeInOutCubic);
      return kMillionaireRungCount - (kMillionaireRungCount - MillionaireExplainBeats.fallFrom) * slide;
    }
    final double t = _at(MillionaireExplainBeats.fall, MillionaireExplainBeats.landed, curve: Curves.easeInCubic);
    final double fallen =
        MillionaireExplainBeats.fallFrom - (MillionaireExplainBeats.fallFrom - MillionaireExplainBeats.fallTo) * t;
    // And back up: withdrawing is what a family does while it is still playing,
    // so the light returns to the rung it was on and the money with it.
    final double back = _at(MillionaireExplainBeats.rewind, MillionaireExplainBeats.rewind + 0.55, curve: AppMotion.emphasized);
    return fallen + (MillionaireExplainBeats.fallFrom - fallen) * back;
  }

  /// The rung the rail is lit on. The rail takes a whole rung, the way the mode
  /// climbs one rung at a time.
  int get _rung {
    // Landed and still down: the haven holds until the withdraw beat rewinds it.
    if (seconds >= MillionaireExplainBeats.landed && seconds < MillionaireExplainBeats.rewind) {
      return MillionaireExplainBeats.fallTo;
    }
    return _light.round().clamp(1, kMillionaireRungCount);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double w = box.maxWidth;
        final double h = box.maxHeight;
        final double s = math.min(w / 364, h / 867).clamp(0.62, 2.6);

        // The camera: a push in for the money, a pull back for the three havens,
        // and a lift when the cheque needs the bottom of the frame.
        final double push = 0.05 *
            _at(MillionaireExplainBeats.million, MillionaireExplainBeats.million + 0.8) *
            (1 - _at(MillionaireExplainBeats.medals, MillionaireExplainBeats.medals + 0.6));
        final double pull = 0.04 *
            _at(MillionaireExplainBeats.havens, MillionaireExplainBeats.havens + 0.8) *
            (1 - _at(MillionaireExplainBeats.fall, MillionaireExplainBeats.fall + 0.6));
        final double scale = 1 + push - pull;

        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: MillionairePalette.railBorder),
            color: MillionairePalette.ink,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                _studio(w, h),
                Transform.scale(
                  scale: scale,
                  alignment: Alignment.center,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      _ladderWindow(w, h, s),
                      // The scrim goes behind him, not over him: he is the one
                      // thing in the frame that stays bright while the set
                      // recedes, and drawn over him it dimmed the presenter with
                      // the wall he stands in front of.
                      _hostScrim(w),
                      if (!hideHost) _host(w, h, s),
                      _counter(w, h, s),
                      _havens(w, h, s),
                      _cheque(w, h, s),
                      _medals(w, h, s),
                      _caption(w, h, s),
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

  /// The studio, from the mode's own rendered bands: the wall brightens as the
  /// light climbs the ladder, which is what the real screen does, so the two
  /// cannot drift apart.
  Widget _studio(double w, double h) {
    final double up = _at(MillionaireExplainBeats.wake, MillionaireExplainBeats.wake + 1.3);
    final int band = MillionaireStudioBands.bandOf(_rung);
    final String? path = MillionaireStudioBands.paths[band];

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // The floor, always painted, so a band that is still decoding leaves a
        // room rather than a hole.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                MillionairePalette.navy,
                MillionairePalette.floorMid,
                MillionairePalette.floorBottom,
              ],
              stops: <double>[0, 0.62, 1],
            ),
          ),
        ),
        if (path != null)
          Opacity(
            opacity: up,
            // The camera comes down a step. The band asset carries its own
            // crowd at about 60% of its height and bare floor under it, so the
            // frame's lowest quarter was empty floor in every beat - the same
            // void, three times. Scaling about the top edge brings the crowd
            // down to the caption hairline and puts the floor out of shot
            // instead of painting something decorative into the gap. Cover
            // already fills the box, so this only crops: nothing is stretched.
            child: Transform.scale(
              scale: 1.12,
              alignment: Alignment.topCenter,
              child: Image.asset(
                path,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                // A band swap is a light change, not a cut: keep the last frame
                // while the next one decodes.
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        // A pool of floor light under the audience. The band asset's crowd is
        // 24-28 of 255 - dark by design - so without a pool the front of the
        // stage is silhouettes against silhouettes and reads as absence at a
        // glance. This is the step the set needs: the crowd's edge catches the
        // light, which is what makes the bottom of the frame a room rather than
        // a dark band. It sits over the image because the image is opaque, and
        // it is warm and weak so the silhouettes keep their shape.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.1, 1.35),
              radius: 0.85,
              colors: <Color>[
                MillionairePalette.amberLit.withValues(alpha: 0.16),
                MillionairePalette.amberLit.withValues(alpha: 0.0),
              ],
              stops: const <double>[0, 1],
            ),
          ),
        ),
        // The room at night, so the ladder and the words are the brightest
        // things in the frame.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: <Color>[
                MillionairePalette.ink.withValues(alpha: 0.78),
                MillionairePalette.ink.withValues(alpha: 0.45),
                MillionairePalette.ink.withValues(alpha: 0.20),
              ],
              stops: const <double>[0, 0.40, 1],
            ),
          ),
        ),
        // The floor light, not a blackout. This scrim was ink at 0.9 over the
        // bottom 42% of the frame, and it crushed the band asset's own crowd
        // into featureless navy: the audience was there, at 24-28 of 255, and
        // the frame read as an empty floor in every beat. The crowd's edge
        // against the lit floor is the detail that makes the bottom of the
        // frame a room, so the scrim now only takes the glare off the caption's
        // own band and leaves the silhouettes above it alone.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: <Color>[
                MillionairePalette.ink.withValues(alpha: 0.9),
                MillionairePalette.ink.withValues(alpha: 0),
              ],
              stops: const <double>[0, 0.06],
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ rail

  /// The mode's own ladder, down the side of the frame, lit where the light is.
  // The three columns, as fractions of the frame. The piece had three widgets
  // each anchored to its own edge, which is why emptying the middle just moved
  // the emptiness to the right: nothing shared a grid. The ladder gets the
  // widest column because it is the thing being explained, the money sits
  // between it and the host, and the host stands in the last column with room to
  // react.
  /// The frame's columns, as fractions of the width. One place defines the
  /// grid, and the clearance test reads these rather than a literal, so the
  /// test cannot drift out of step with the layout it is measuring.
  static const double ladderCol = 0.36;
  static const double moneyCol = 0.72;

  /// A window on the ladder, not the whole board.
  ///
  /// Fifteen rungs at a legible size is what pushed the ladder into a third of
  /// the frame and left the middle of the picture with nothing in it. Seven rows
  /// around the lit rung is enough to read the ladder as a structure that
  /// continues, and it gives the money the width it needs. The window follows
  /// the light, and both edges fade so the rows above and below read as a slice
  /// of something longer rather than as a clipped list.
  Widget _ladderWindow(double w, double h, double s) {
    // The whole tree, stationary. A window that changed how many rows it showed
    // between beats read as the board resizing itself - four rows at the hundred,
    // six at the million, eleven at the landing - and at the top of the board it
    // left the upper half of the column as bare wall. Fifteen rungs at the
    // column's full height is the thing a player wants anyway: the million is
    // always above them. The light now moves inside a ladder that does not.
    final double railH = h * 0.94;
    final int visible = kMillionaireRungCount;
    // The rows are sized by the window, not the other way round: a fixed 44 px
    // row left the bottom quarter of the frame bare in every beat, because the
    // window stopped at 0.80h and the caption starts below it. The window now
    // owns that height, so the ladder's numerals grow with it and the column
    // runs from the top of the frame to the caption instead of ending in navy.
    final double row = railH / visible;
    final double rowTop = 6 * s + (railH - row * kMillionaireRungCount) / 2;
    // Twelve rows, not seven: seven was a window on the ladder, twelve is the
    // ladder being the frame's vertical spine. It fills the top and bottom with
    // structure instead of navy, and it is the same widget either way.
    final double windowH = row * visible;
    final double windowTop = (h - windowH) / 2;
    // The window is anchored to the money, not scrolled by the light alone: the
    // row the piece is talking about sits in the middle of the window, and the
    // rows that do not fit are the ones the narration is not on. The clamp keeps
    // the board's own ends where they are, so the top prize does not float in a
    // window that has run off the ladder.
    // No containment clamp: the row the piece is talking about is always the
    // row in the middle of the window, and where the window runs past the end of
    // the board the fade covers it, which is the honest picture - above the
    // million there is nothing, and below the hundred there is nothing.
    // No anchor and no shift: the ladder is fixed, so the row the piece is
    // talking about is wherever it really is on the board. The only motion in
    // this column is the light and the money.
    const double shift = 0.0;
    const double fade = 0.04;
    if (const bool.fromEnvironment('EXPLAIN_DIAG')) {
      debugPrint(
        'DIAG t=$seconds light=$_light rung=$_rung centred=${_light.round()} '
        'amount=${kMillionaireAmounts[_light.round().clamp(1, kMillionaireRungCount) - 1]} '
        'row=$row rowTop=$rowTop windowTop=$windowTop windowH=$windowH shift=$shift railH=$railH '
        'topRow=${kMillionaireRungCount - ((windowTop + shift - rowTop) / row).round()} '
        'centreRung=${(kMillionaireRungCount - ((windowTop + windowH / 2 + shift - rowTop) / row - 0.5)).toStringAsFixed(2)}',
      );
    }
    return Positioned.fill(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (Rect bounds) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const <Color>[Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
          stops: <double>[
            0,
            ((windowTop + windowH * fade) / h).clamp(0.0, 1.0),
            ((windowTop + windowH * (1 - fade)) / h).clamp(0.0, 1.0),
            1,
          ],
        ).createShader(bounds),
        child: ClipRect(
          clipper: _LadderClipper(windowTop, windowH),
          child: Transform.translate(
            offset: const Offset(0, -shift),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                _rail(w, h, s),
                _railGlide(w, h, s),
                _railGlow(w, h, s),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rail(double w, double h, double s) {
    return Positioned(
      left: 0,
      top: 6 * s,
      height: h * 0.80,
      child: SizedBox(
        width: w * ladderCol,
        child: MillionaireLadderRail(
          // No current rung: the rail's own tab exists only at whole rungs, and
          // drawn under the glide it read as a snap with a ghost behind it. The
          // light in this piece is [_railGlide], which moves continuously, and
          // the amounts stay in their own colours so the row under it is still
          // legible while it passes.
          rung: 0,
          open: false,
          onTap: () {},
          closedWidth: w * ladderCol,
        ),
      ),
    );
  }

  /// The light, between rungs.
  ///
  /// The rail takes a whole rung - `rung` is an `int`, and that is the mode's own
  /// widget - so a curve spent on the way down or back up was destroyed by the
  /// rounding: the band went 265, 221, 177, one frame on the middle rung, and
  /// the ease never reached the screen. This is a soft amber wash at the light's
  /// real position, drawn over the rail and under every graphic, so the climb,
  /// the fall and the rewind are one continuous motion with the rail's own tab
  /// marking the rung it is heading for.
  Widget _railGlide(double w, double h, double s) {
    final double on = _at(MillionaireExplainBeats.wake, MillionaireExplainBeats.wake + 0.9);
    if (on <= 0) {
      return const SizedBox.shrink();
    }
    final double railH = h * 0.80;
    final double row = ((railH - 10) / kMillionaireRungCount).clamp(18.0, 44.0);
    final double top = 6 * s + (railH - row * kMillionaireRungCount) / 2;
    final double y = top + (kMillionaireRungCount - _light) * row;
    // Full height on a rung, half height between two: at full height in transit
    // its top edge crossed the bottom of one amount and its bottom edge the top
    // of the next, so neither was current and the pointer stopped pointing.
    final double offRung = (_light - _light.roundToDouble()).abs() * 2;
    final double bandH = row * (1 - 0.5 * offRung);
    return Positioned(
      left: 0,
      top: y + (row - bandH) / 2,
      width: w * ladderCol,
      height: bandH,
      child: IgnorePointer(
        child: Opacity(
          opacity: on,
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: 3 * s),
            decoration: BoxDecoration(
              // A wash, not a filled band: the fill is a vertical gradient that
              // has faded out by the time it reaches either edge, so the band
              // has no horizontal line to draw through an amount as it passes -
              // at half height a crisp edge sat across the top of the number it
              // was leaving, and it read as a rendering fault rather than as
              // light. The colour stays low enough that the haven amounts, which
              // are gold, keep being gold: gold on amber is the lowest contrast
              // pair in the rail and a heavier fill made them look like one
              // object. Nothing here touches the rail's own colours.
              borderRadius: BorderRadius.circular(6),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  MillionairePalette.amber.withValues(alpha: 0),
                  MillionairePalette.amber.withValues(alpha: 0.26),
                  MillionairePalette.amber.withValues(alpha: 0),
                ],
                stops: const <double>[0, 0.5, 1],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The rung the money came from, lit on the rail itself.
  ///
  /// The cheque and the ladder have to be visibly the same object: the figure
  /// the last beat is about was twenty pixels tall in the corner while the
  /// centre of the frame was an empty spotlight, and a viewer who does not
  /// already know the ladder could not join them.
  Widget _railGlow(double w, double h, double s) {
    final double light = _at(MillionaireExplainBeats.withdraw, MillionaireExplainBeats.withdraw + 0.5);
    if (light <= 0) {
      return const SizedBox.shrink();
    }
    // The rail's own geometry: fifteen equal rows, centred, 44 px cap.
    final double railH = h * 0.80;
    final double row = ((railH - 10) / kMillionaireRungCount).clamp(18.0, 44.0);
    final double top = 6 * s + (railH - row * kMillionaireRungCount) / 2;
    final double y = top + (kMillionaireRungCount - _light) * row;
    return Positioned(
      left: 0,
      top: y,
      // Runs to the cheque's own edge: a band that stops eighty pixels short
      // reads as a line that lost its leader, not as the join it exists to make.
      width: w * ladderCol + 8 * s,
      height: row,
      child: IgnorePointer(
        child: Opacity(
          opacity: light.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  MillionairePalette.amber.withValues(alpha: 0.45 * light),
                  MillionairePalette.amber.withValues(alpha: 0),
                ],
              ),
              border: Border.symmetric(
                horizontal: BorderSide(color: MillionairePalette.amberLit.withValues(alpha: 0.85 * light)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ host

  /// The host, on the set the mode's own screen builds
  /// (`millionaire_question_screen.dart` puts him at 73% of the width, 14.5% of
  /// the height, half the screen tall), with a pose per beat.
  ///
  /// Smaller and further right than that screen, and not for a whim: there he
  /// stands behind the answer grid, and here the money plates are what the
  /// family has to read. At the screen's own size his box ran from 195 to 345
  /// of 364 and left the centre column no width at all.
  ///
  /// Drawn through [HostFigure] and told what to do through [CharacterBeat], so
  /// the figure that lands under this animation is whatever the character lane
  /// delivers. Nothing here knows what he looks like.
  Widget _host(double w, double h, double s) {
    final double enter = _at(MillionaireExplainBeats.wake, MillionaireExplainBeats.wake + 0.9, curve: AppMotion.emphasized);
    if (enter <= 0) {
      return const SizedBox.shrink();
    }
    final double height = h * 0.44;
    final Size box = HostFigure.boxOf(height);
    return Positioned(
      left: w * ((moneyCol + 1) / 2) - box.width / 2,
      // His feet land on the crowd's line. At 0.150h he stood with 89 logical px
      // of bare floor under him and read as hovering above the audience rather
      // than in front of it - the composition never decided where the floor was.
      // 0.286h puts the bottom of his box (0.44h tall) on the crowd's silhouette.
      top: h * 0.347,
      width: box.width,
      height: box.height,
      child: Opacity(
        opacity: enter,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            // His contact shadow. Without one his shoes ended on a lit floor
            // with nothing under them, and a cutout with no shadow reads as
            // pasted on however well its bottom edge is placed - which is what
            // three moves of his y could not fix. Soft by construction (a radial
            // gradient to zero, no rim), elliptical because the floor's
            // perspective is not the figure's, and cool rather than black
            // because the floor is blue.
            Positioned(
              left: box.width * 0.16,
              right: box.width * 0.16,
              bottom: height * 0.08,
              height: height * 0.06,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: <Color>[
                      MillionairePalette.ink.withValues(alpha: 0.50),
                      MillionairePalette.ink.withValues(alpha: 0.0),
                    ],
                    stops: const <double>[0.10, 0.92],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              // Mirrored: he stands in the right column and the money is to his
              // left, so he faces it. A hand to the head looking at nothing is a
              // pose; the same hand looking at the cheque is the reaction the
              // beat needs.
              child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()..scaleByDouble(-1.0, 1.0, 1.0, 1.0),
          child: HostFigure(
          beat: _hostBeat,
          height: height,
          // The explainer's clock is `seconds`, so the reaction is pinned to it
          // rather than to a ticker: the same frame is the same picture every
          // time, which is what the frames and the recording are built on.
          motion: false,
          reaction: _hostReaction,
            progress: _hostProgress,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The set steps back behind the money. He keeps his slot, but the plates and
  /// the cheque are read over his suit unless the frame is darker there, so the
  /// right of the picture takes a scrim: in front of him, behind every graphic.
  Widget _hostScrim(double w) {
    final double on = _at(MillionaireExplainBeats.wake, MillionaireExplainBeats.wake + 0.9);
    if (on <= 0) {
      return const SizedBox.shrink();
    }
    return Positioned.fill(
      child: IgnorePointer(
        child: Opacity(
          opacity: on,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: <Color>[
                  MillionairePalette.ink.withValues(alpha: 0),
                  MillionairePalette.ink.withValues(alpha: 0.10),
                  MillionairePalette.ink.withValues(alpha: 0.46),
                ],
                stops: const <double>[0.50, 0.66, 0.86],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The two moments that are not a beat. The night ending is not a beat, and a
  /// host who answers losing the run with the same shrug he gives a wrong answer
  /// has said nothing: [RefereeReaction.defeat] is the only reaction that leaves
  /// his face, and [RefereeReaction.celebrate] is bigger than [RefereeReaction.correct] on every
  /// axis. Everything before the landing still comes from the beat.
  ///
  /// Do not make these two poses symmetrical. The arms are the whole read: at a
  /// phone's size the mouth and the brows blur into a general expression, and
  /// what tells a viewer he lost the run rather than kept the money is that one
  /// arm is folded at the landing and both are overhead at the withdrawal. The
  /// silhouette has to differ, not just the face. A later pass that tidies these
  /// into one gesture loses the only cue that survives the small screen.
  RefereeReaction? get _hostReaction {
    if (seconds >= MillionaireExplainBeats.withdraw) {
      return RefereeReaction.celebrate;
    }
    if (seconds >= MillionaireExplainBeats.landed) {
      return RefereeReaction.defeat;
    }
    return null;
  }

  /// Where the reaction's own clip is, from the beat it belongs to, so the arms
  /// move with the piece instead of on a ticker of their own.
  double? get _hostProgress {
    const double clip = 0.9;
    if (seconds >= MillionaireExplainBeats.withdraw) {
      return ((seconds - MillionaireExplainBeats.withdraw) / clip).clamp(0.0, 1.0);
    }
    if (seconds >= MillionaireExplainBeats.landed) {
      return ((seconds - MillionaireExplainBeats.landed) / clip).clamp(0.0, 1.0);
    }
    if (seconds >= MillionaireExplainBeats.fall) {
      return ((seconds - MillionaireExplainBeats.fall) / clip).clamp(0.0, 1.0);
    }
    if (seconds >= MillionaireExplainBeats.million) {
      return ((seconds - MillionaireExplainBeats.million) / clip).clamp(0.0, 1.0);
    }
    return (seconds / clip).clamp(0.0, 1.0);
  }

  /// What he is doing: waiting through the climb and the lifelines, hyped when
  /// the light reaches the million, tense while the run falls, gutted when it
  /// lands on the haven, pleased when the money is kept.
  CharacterBeat get _hostBeat {
    if (seconds >= MillionaireExplainBeats.withdraw) {
      return CharacterBeat.win;
    }
    if (seconds >= MillionaireExplainBeats.landed) {
      return CharacterBeat.loss;
    }
    if (seconds >= MillionaireExplainBeats.fall) {
      return CharacterBeat.tension;
    }
    if (seconds >= MillionaireExplainBeats.million && seconds < MillionaireExplainBeats.medals) {
      return CharacterBeat.hype;
    }
    return CharacterBeat.waiting;
  }

  // --------------------------------------------------------------- counter

  /// What the ladder is worth right now, big, while the light climbs: the hook
  /// is the number going up, and a rung counter beside it so a player can see
  /// how far fifteen questions is.
  Widget _counter(double w, double h, double s) {
    final double appear = _at(MillionaireExplainBeats.hundred - 0.2, MillionaireExplainBeats.hundred + 0.35);
    if (appear <= 0) {
      return const SizedBox.shrink();
    }
    // The havens take the centre from 9.5, and the cheque takes it from 18.
    final double away = _at(MillionaireExplainBeats.havens, MillionaireExplainBeats.havens + 0.5);
    if (away >= 1) {
      return const SizedBox.shrink();
    }
    final int rung = _rung;
    final int amount = kMillionaireAmounts[rung - 1];
    return Positioned(
      left: w * ladderCol + 8 * s,
      // The host owns the right of the frame, in the slot the mode's own screen
      // gives him, so the money graphics keep to the column beside the rail.
      right: w * (1 - moneyCol) + 4 * s,
      top: 0.215 * h,
      child: Opacity(
        opacity: appear * (1 - away),
        child: Transform.translate(
          offset: Offset(0, 20 * s * (1 - appear)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Text(
                MillionaireStrings.rung(rung, kMillionaireRungCount),
                style: AppTypography.textTheme.labelSmall?.copyWith(
                  fontSize: AppTypeSize.tinyPlus * s,
                  fontWeight: FontWeight.w800,
                  color: MillionairePalette.dim,
                  letterSpacing: 0.4,
                ),
              ),
              SizedBox(height: 6 * s),
              _MoneyLine(
                amount: amount,
                size: AppTypeSize.statement * s,
                // Gold on the rungs that really are havens. This read
                // `>= min(...)`, and the lowest haven is rung five, so eleven
                // of the fifteen rungs came up gold.
                color: kMillionaireSafeRungs.contains(rung)
                    ? MillionairePalette.amberLit
                    : MillionairePalette.cream,
              ),
              SizedBox(height: 8 * s),
              // The rungs left, as a row of ticks: fifteen questions is a
              // number a player should see, not just hear.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (int i = 1; i <= kMillionaireRungCount; i++)
                    Container(
                      width: 5.5 * s,
                      height: 4 * s,
                      margin: EdgeInsets.symmetric(horizontal: 1.2 * s),
                      decoration: BoxDecoration(
                        color: i <= rung
                            ? (kMillionaireSafeRungs.contains(i) ? MillionairePalette.amber : accent)
                            : MillionairePalette.whiteFaint,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- havens

  /// The three safe stations, one plate each, appearing on the three words that
  /// name them, and holding through the silence.
  Widget _havens(double w, double h, double s) {
    final double appear = _at(MillionaireExplainBeats.havens, MillionaireExplainBeats.havens + 0.4);
    if (appear <= 0) {
      return const SizedBox.shrink();
    }
    final double away = _at(MillionaireExplainBeats.landed - 0.4, MillionaireExplainBeats.landed);
    if (away >= 1) {
      return const SizedBox.shrink();
    }
    // One onset per station, in the order the narration names them. The list is
    // sliced to the stations that exist, so a third haven arriving later does
    // not need a second edit here.
    final List<double> onsets = <double>[
      MillionaireExplainBeats.fifth,
      MillionaireExplainBeats.tenth,
      MillionaireExplainBeats.fifteenth,
    ];
    return Positioned(
      left: w * ladderCol + 8 * s,
      // The host owns the right of the frame, in the slot the mode's own screen
      // gives him, so the money graphics keep to the column beside the rail.
      right: w * (1 - moneyCol) + 4 * s,
      top: 0.215 * h,
      child: Opacity(
        opacity: appear * (1 - away),
        child: Column(
          children: <Widget>[
            for (int i = 0; i < MillionaireExplainBeats.havenRungs.length; i++)
              Padding(
                padding: EdgeInsets.only(bottom: 12 * s),
                child: _HavenPlate(
                  s: s,
                  rung: MillionaireExplainBeats.havenRungs[i],
                  amount: kMillionaireAmounts[MillionaireExplainBeats.havenRungs[i] - 1],
                  // Each station lights on its own word, and each one stays lit.
                  lit: _at(onsets[i], onsets[i] + 0.42, curve: AppMotion.emphasized),
                  accent: accent,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- cheque

  /// The money the fall left him, and the way out that keeps it.
  Widget _cheque(double w, double h, double s) {
    final double land = _at(MillionaireExplainBeats.landed - 0.15, MillionaireExplainBeats.landed + 0.35, curve: AppMotion.emphasized);
    if (land <= 0) {
      return const SizedBox.shrink();
    }
    // A hard cut, not a dissolve: the quiz piece cuts for the same reason, and
    // a dissolve put «حفظت الفلوس» and «وقفت بالفلوس» on top of each other for a
    // frame. The label names an action and travels with the number; it does not
    // need to fade to say so.
    final double take = seconds >= MillionaireExplainBeats.withdrawLabel ? 1.0 : 0.0;
    final double kept = _at(MillionaireExplainBeats.kept, MillionaireExplainBeats.kept + 0.6);

    return Positioned(
      left: w * ladderCol + 8 * s,
      // The host owns the right of the frame, in the slot the mode's own screen
      // gives him, so the money graphics keep to the column beside the rail.
      right: w * (1 - moneyCol) + 4 * s,
      // Level with the rung the rail is lit on: the cheque and the ladder have
      // to agree about which number the run ended on.
      top: 0.295 * h,
      child: Opacity(
        opacity: land.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 34 * s * (1 - land)),
          child: Column(
            children: <Widget>[
              // Two rules, two labels, never both at once: a wrong answer ends
              // the run at the haven, and withdrawing is what you do while you
              // are still playing. The same plate carries both because at rung
              // ١٠ they are the same money, but a family must not read the
              // button in the frame that says they lost.
              Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Opacity(
                    opacity: (1 - take).clamp(0.0, 1.0),
                    child: _chequeLabel(
                      s,
                      '${MillionaireStrings.wrong} · ${MillionaireStrings.savedRung}',
                      MillionairePalette.dim,
                    ),
                  ),
                  Opacity(
                    opacity: take.clamp(0.0, 1.0),
                    child: _chequeLabel(s, MillionaireStrings.resultWalk, MillionairePalette.amberLit),
                  ),
                ],
              ),
              SizedBox(height: 10 * s),
              Container(
                key: chequeBox,
                padding: EdgeInsets.symmetric(horizontal: 18 * s, vertical: 16 * s),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[MillionairePalette.amberLit, MillionairePalette.amber],
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.brassSoft.withValues(alpha: 0.6 + 0.4 * kept)),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: MillionairePalette.chequeShadow,
                      blurRadius: 26 * s,
                      offset: Offset(0, 12 * s),
                    ),
                    if (kept > 0.02)
                      BoxShadow(color: MillionairePalette.amber.withValues(alpha: 0.35 * kept), blurRadius: 30 * s),
                  ],
                ),
                child: _MoneyLine(
                  // The rung the light is on, not the rung the fall landed on:
                  // the cheque and the ladder are the same object.
                  amount: kMillionaireAmounts[_rung - 1],
                  // The cheque is the subject of this piece, so it is set at
                  // statement size rather than at button size: at 18 it was
                  // smaller than the ladder's own amounts beside it, and the
                  // thing being explained has to be the biggest thing in frame.
                  size: AppTypeSize.statement * s,
                  color: AppColors.onBrass,
                ),
              ),
              SizedBox(height: 14 * s),
              Opacity(
                opacity: take.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, 14 * s * (1 - take)),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 7 * s),
                    decoration: BoxDecoration(
                      color: MillionairePalette.ink.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: accent.withValues(alpha: 0.8)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.savings_rounded, size: 14 * s, color: accent),
                        SizedBox(width: 6 * s),
                        Text(
                          MillionaireStrings.takeMoney,
                          style: AppTypography.textTheme.labelSmall?.copyWith(
                            fontSize: AppTypeSize.tinyPlus * s,
                            fontWeight: FontWeight.w800,
                            color: MillionairePalette.cream,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- medals

  /// The four lifelines, as the mode's own medals, dropped in one at a time.
  Widget _medals(double w, double h, double s) {
    // The lifelines are not what the piece is about, and left in the frame they
    // were the brightest thing below the money and competed with the cheque at
    // the height the eye is working. They have their own beat: they arrive with
    // the narration and they are gone before the havens, so outside that beat
    // there are no medals in the picture at all.
    final double enter = _at(MillionaireExplainBeats.medals, MillionaireExplainBeats.medals + 0.5, curve: AppMotion.emphasized) *
        (1 - _at(MillionaireExplainBeats.havens - 0.35, MillionaireExplainBeats.havens, curve: AppMotion.emphasized));
    if (enter <= 0) {
      return const SizedBox.shrink();
    }
    return Positioned(
      left: 104 * s,
      right: 6 * s,
      top: 0.630 * h,
      child: Opacity(
        opacity: enter,
        child: Row(
          children: <Widget>[
            for (int i = 0; i < shippedLifelines.length; i++)
              Expanded(
                child: Opacity(
                  // Each medal lands on its own beat: four objects, four
                  // arrivals, not one row fading in. The fall is on the app's
                  // spring, so a medal arrives and settles.
                  opacity: _at(
                    MillionaireExplainBeats.medals + 0.12 * i,
                    MillionaireExplainBeats.medals + 0.12 * i + 0.28,
                  ),
                  child: Transform.translate(
                    offset: Offset(
                      0,
                      -16 * s *
                          (1 -
                              _spring(
                                MillionaireExplainBeats.medals + 0.12 * i,
                                MillionaireExplainBeats.medals + 0.12 * i + 0.28,
                              )),
                    ),
                    child: MillionaireMedalRow(
                      lifelines: <MillionaireLifeline>[shippedLifelines[i]],
                      isUsed: (MillionaireLifeline _) => false,
                      onUse: (MillionaireLifeline _) {},
                      enabled: false,
                      disc: 50 * s,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- caption

  /// The words, always: a muted phone and a deaf player get the explanation as
  /// text, and the title says which mode is being explained.
  Widget _caption(double w, double h, double s) {
    return Positioned(
      left: 10 * s,
      right: 10 * s,
      bottom: 10 * s,
      child: Container(
        padding: EdgeInsets.fromLTRB(2 * s, 8 * s, 2 * s, 4 * s),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: MillionairePalette.railBorder.withValues(alpha: 0.7)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // No cross-fade: a subtitle that dissolves through its own next line
            // is two sentences on top of each other for a quarter of a second.
            Text(
              sentence,
              key: ValueKey<int>(sentenceIndex),
              textAlign: TextAlign.center,
              style: AppTypography.textTheme.bodyMedium?.copyWith(
                fontSize: AppTypeSize.small * s,
                height: 1.45,
                color: MillionairePalette.cream,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The line above the cheque, at the size the mode writes a label.
Widget _chequeLabel(double s, String text, Color color) {
  return Text(
    text,
    textAlign: TextAlign.center,
    maxLines: 1,
    style: AppTypography.textTheme.labelSmall?.copyWith(
      fontSize: AppTypeSize.tinyPlus * s,
      fontWeight: FontWeight.w800,
      color: color,
    ),
  );
}

/// One safe station: its rung, its money, and the word for what it is.
class _HavenPlate extends StatelessWidget {
  const _HavenPlate({
    required this.s,
    required this.rung,
    required this.amount,
    required this.lit,
    required this.accent,
  });

  final double s;
  final int rung;
  final int amount;
  final double lit;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      // Present before it is named, then lit: a station that is not there yet
      // leaves the frame empty for the three seconds the caption spends
      // introducing it.
      opacity: (0.45 + 0.55 * lit).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(14 * s * (1 - lit), 0),
        child: Container(
          height: 78 * s,
          padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 8 * s),
          decoration: BoxDecoration(
            // Solid: a haven plate is a card in the family's hand, and at 0.72
            // his suit read straight through the amount.
            color: MillionairePalette.ink.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: Color.lerp(
                MillionairePalette.railBorder,
                MillionairePalette.amber.withValues(alpha: 0.9),
                lit,
              )!,
            ),
            boxShadow: <BoxShadow>[
              if (lit > 0.05)
                BoxShadow(color: MillionairePalette.amber.withValues(alpha: 0.22 * lit), blurRadius: 18 * s),
            ],
          ),
          child: Row(
            children: <Widget>[
              // The diamond, not the rung number. A 13 pt circle holding the
              // Arabic-Indic five is a ring inside a ring, and at that size it
              // reads as a zero - a badge that has to be decoded is worse than
              // no badge. The gold diamond is the mark the ladder itself uses
              // for a safe rung, so the card is tied to its rung by a shape that
              // holds at any size, and the amount is the card's identity.
              SizedBox(
                width: 22 * s,
                child: Center(
                  child: Transform.rotate(
                    angle: 0.7854,
                    child: Container(
                      width: 8 * s,
                      height: 8 * s,
                      color: MillionairePalette.gold.withValues(alpha: 0.55 + 0.45 * lit),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 4 * s),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _MoneyLine(
                      amount: amount,
                      size: AppTypeSize.small * s,
                      color: Color.lerp(MillionairePalette.dim, MillionairePalette.cream, lit)!
                          .withValues(alpha: 1),
                    ),
                    SizedBox(height: 2 * s),
                    Text(
                      MillionaireStrings.haven,
                      maxLines: 1,
                      style: AppTypography.textTheme.labelSmall?.copyWith(
                        fontSize: AppTypeSize.micro * s,
                        fontWeight: FontWeight.w700,
                        color: MillionairePalette.dim,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Money in a narrow column: the number, then the pound, smaller. Wrapped in a
/// scale-down so it can never be cut to «٣٢,...», which is what a plain Text did
/// when the column lost the width the host now stands in.
class _MoneyLine extends StatelessWidget {
  const _MoneyLine({
    required this.amount,
    required this.size,
    required this.color,
  });

  final int amount;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final TextStyle? base = AppTypography.textTheme.labelLarge;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.center,
      child: RichText(
        textDirection: TextDirection.rtl,
        text: TextSpan(
          children: <TextSpan>[
            TextSpan(
              text: millionaireMoney(amount),
              style: base?.copyWith(
                fontSize: size,
                fontWeight: FontWeight.w800,
                color: color,
                height: 1.05,
              ),
            ),
            TextSpan(
              text: ' ${MillionaireStrings.pound}',
              style: base?.copyWith(
                fontSize: size * 0.62,
                fontWeight: FontWeight.w700,
                color: color,
                height: 1.05,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The ladder window: everything outside the band is cut, so the rail's own
/// fifteen rows stop pretending to be the picture.
class _LadderClipper extends CustomClipper<Rect> {
  const _LadderClipper(this.top, this.height);
  final double top;
  final double height;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, top, size.width, height);

  @override
  bool shouldReclip(_LadderClipper oldClipper) =>
      oldClipper.top != top || oldClipper.height != height;
}
