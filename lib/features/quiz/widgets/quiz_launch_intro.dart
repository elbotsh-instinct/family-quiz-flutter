import 'dart:async';
import 'dart:math' as math;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:family_quiz/features/quiz/quiz_category_style.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_sound.dart';
import 'package:material_ui/material_ui.dart';

/// The moment the night begins.
///
/// Two lengths, chosen by context rather than by a setting, because this family
/// opens the app many times a night and five seconds of ceremony on every one of
/// them stops being ceremony:
///
///  * [QuizLaunchIntro.full] - 3.0 s, the first game of the session. The wheel
///    draws and names the four families, the twenty-one categories rise into
///    their real 6/5/6/4 rows in their own colours, the tea glass fills, the
///    title stamps in and draws its rule, and the tea settles.
///  * [QuizLaunchIntro.short] - 2.4 s, every game after that in the same session.
///    Wheel and tea only: the two things that mean "tonight", without the roll
///    call.
///
/// A tap anywhere skips it. Reduce-motion skips it outright rather than showing
/// a still of it, because the point of the intro is the movement.
/// How many games this app session has started.
///
/// Static on purpose: the intro's length depends on the session, not on the
/// widget tree, so leaving the mode and coming back must not hand out another
/// full sequence. Nothing else reads it, and it is not persisted - a new launch
/// of the app is a new session.
abstract final class QuizIntroSession {
  static int gamesStarted = 0;

  /// The first game of the session gets the full sequence; the rest get the
  /// short cut.
  static bool get brief => gamesStarted > 0;

  static void noteGameStarted() => gamesStarted++;
}

class QuizLaunchIntro extends StatefulWidget {
  const QuizLaunchIntro({
    super.key,
    required this.picked,
    required this.rows,
    required this.onDone,
    this.short = false,
    this.muted = false,
  });

  /// How many categories are on tonight, shown under the title.
  final int picked;

  /// The row count the family chose, which the tea glass fills to.
  final int rows;

  /// Wheel and tea only, 2.4 s instead of 3.0 s.
  final bool short;

  /// From the settings store. No sound at all when this is on.
  final bool muted;

  final VoidCallback onDone;

  /// The full sequence, for the first game of a session.
  ///
  /// 3.0 s, not 5.2: the sequence is the door into the game, and five seconds of
  /// door on the first game of every session is time the family spends watching
  /// instead of playing. The beats keep their order and their fractions of the
  /// run, so nothing is dropped; they are all played faster. A tap still skips
  /// it outright, and the test pins the number so it cannot drift back up.
  static const Duration full = Duration(milliseconds: 3000);

  /// Wheel and tea only, for a repeat game in the same session.
  static const Duration brief = Duration(milliseconds: 2400);

  @override
  State<QuizLaunchIntro> createState() => _QuizLaunchIntroState();
}

class _QuizLaunchIntroState extends State<QuizLaunchIntro> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.short ? QuizLaunchIntro.brief : QuizLaunchIntro.full,
  );

  bool _skipped = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) {
        _finish();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (MediaQuery.disableAnimationsOf(context)) {
        _finish();
        return;
      }
      // Started after a tap, so a browser's autoplay rule is already satisfied.
      if (!widget.muted) {
        // Started after a tap, so a browser's autoplay rule is already satisfied.
        launchSound.play(widget.short ? 'audio/launch_intro_short.wav' : 'audio/launch_intro.wav');
      }
      _controller.forward();
    });
  }

  void _finish() {
    if (_skipped) {
      return;
    }
    _skipped = true;
    unawaited(launchSound.stop());
    widget.onDone();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// One beat of the timeline as a 0-1 value with its own easing.
  double _beat(double from, double to, {Curve curve = AppMotion.standard}) {
    final double span = to - from;
    if (span <= 0) {
      return 1;
    }
    final double t = ((_controller.value - from) / span).clamp(0.0, 1.0);
    return curve.transform(t);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: AppGradients.room),
          child: SafeArea(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, _) {
                // Full bleed: the intro is its own screen, not a content
                // screen with a footer band, so the three groups use the whole
                // height - cards at the top, the wheel in the middle, the title
                // block low and big.
                return Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: <Widget>[
                    if (!widget.short) _cards() else const SizedBox.shrink(),
                    _wheel(),
                    if (!widget.short) _title() else const SizedBox.shrink(),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- beat 2: cards

  static List<List<String>> _rows() {
    final Map<String, List<String>> byGroup = <String, List<String>>{
      for (final QuizGroupCopy group in QuizCategoryTable.groups) group.key: <String>[],
    };
    for (final QuizCategoryCopy copy in QuizCategoryTable.categories) {
      byGroup[copy.group]?.add(copy.bankName);
    }
    return <List<String>>[
      for (final QuizGroupCopy group in QuizCategoryTable.groups) byGroup[group.key]!,
    ];
  }

  /// Eight cards, dealt one after another into a loose cluster.
  ///
  /// The first cut laid out all twenty-one as a tight block of equal squares,
  /// and a tight block of equal squares reads as a swatch sheet, not as a set of
  /// cards someone is about to play with. Fewer, bigger, with air between them,
  /// each at its own angle and landing on its own beat, is what makes the beat
  /// say "the family is sitting down to play" instead of "here is a grid".
  Widget _cards() {
    final List<List<String>> groups = _rows();
    // Two from each of the four families, not the first eight off the top of the
    // deck: the intro is the one place whose whole point is that there are four
    // kinds of thing to play, and a cluster that happens to be six green cards
    // reads as a pile of one colour. Angles and arrival are untouched.
    final List<(String, int)> dealt = <(String, int)>[
      for (int round = 0; round < 2; round++)
        for (int family = 0; family < groups.length; family++)
          if (groups[family].length > round) (groups[family][round], family),
    ].take(8).toList();

    // Fixed, not random: the same eight cards land in the same places every
    // time, so the beat is a composition rather than a lottery.
    const List<Offset> places = <Offset>[
      Offset(-108, -46),
      Offset(-36, -58),
      Offset(38, -50),
      Offset(108, -34),
      Offset(-84, 30),
      Offset(-8, 42),
      Offset(70, 34),
      Offset(124, 56),
    ];
    const List<double> angles = <double>[-0.13, 0.06, -0.05, 0.12, 0.10, -0.10, 0.05, -0.06];

    return SizedBox(
      height: 190,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          for (int i = 0; i < dealt.length; i++)
            _oneCard(
              name: dealt[i].$1,
              family: dealt[i].$2,
              index: i,
              at: places[i],
              angle: angles[i],
            ),
        ],
      ),
    );
  }

  /// The four family colours, in the order the families are declared. The card
  /// face carries the family, the glyph carries the category inside it.
  static const List<Color> _familyAccents = <Color>[
    AppColors.brass,
    AppColors.teal,
    AppColors.clay,
    AppColors.sapphire,
  ];

  Widget _oneCard({
    required String name,
    required int family,
    required int index,
    required Offset at,
    required double angle,
  }) {
    // Dealt, not faded in: each card drops a little and straightens into its
    // angle, about 135 ms apart, so the eye follows a sequence of objects.
    final double start = 0.10 + index * 0.026;
    final double t = _beat(start, start + 0.10, curve: AppMotion.emphasized);
    final QuizCategoryStyle style = QuizCategoryStyle.of(name);
    final Color accent = _familyAccents[family % _familyAccents.length];
    return Transform.translate(
      offset: at + Offset(0, -26 * (1 - t)),
      child: Transform.rotate(
        angle: angle * t,
        child: Transform.scale(
          scale: 0.88 + 0.12 * t,
          child: Opacity(
            opacity: t,
            child: Container(
              width: 62,
              height: 76,
              decoration: BoxDecoration(
                color: Color.alphaBlend(accent.withValues(alpha: 0.30), AppColors.surface),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: accent.withValues(alpha: 0.65)),
                boxShadow: <BoxShadow>[
                  const BoxShadow(color: AppColors.shadow, blurRadius: 10, offset: Offset(0, 6)),
                ],
              ),
              child: Center(child: Icon(style.icon, size: 24, color: accent)),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- beat 1 and 3

  Widget _wheel() {
    const double height = 290;
    final double sweep = _beat(0, widget.short ? 0.30 : 0.20);
    final double fill = _beat(
      widget.short ? 0.34 : 0.38,
      widget.short ? 0.74 : 0.62,
      curve: AppMotion.emphasized,
    );
    const List<QuizGroupCopy> groups = QuizCategoryTable.groups;

    // As wide as the screen: the four names sit outside the ring and must not be
    // pushed off the edges of a 412-wide phone.
    return SizedBox(
      width: double.infinity,
      height: height,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(painter: _WheelPainter(sweep: sweep)),
              ),
              for (int i = 0; i < groups.length; i++) _familyName(groups[i], i, sweep, w, height),
              _glass(fill),
            ],
          );
        },
      ),
    );
  }

  /// A family name at one of the wheel's four stations, large enough to read at
  /// 412 wide - naming the four families is the point of the wheel, so a name
  /// nobody can read would make the whole object decoration.
  Widget _familyName(QuizGroupCopy group, int index, double sweep, double width, double height) {
    // Same radius the ring is drawn at, so a name sits just outside its station
    // instead of on top of the arc.
    const double radius = 112;
    const double gap = 9;
    const double sideBox = 78;
    const double endBox = 150;
    final double cx = width / 2;
    final double cy = height / 2;
    final double revealAt = (index + 1) / 4 * 0.9;
    final double t = sweep <= 0 ? 0 : ((sweep - revealAt) / 0.10).clamp(0.0, 1.0);
    // Station order matches the order the ring is drawn in: top, right, bottom,
    // left. The top and bottom names get the full width; the side names get what
    // is left between the ring and the screen edge.
    final bool side = index.isOdd;
    final double boxW = side ? sideBox : endBox;
    final Offset at = switch (index) {
      0 => Offset(cx, cy - radius - 20),
      1 => Offset(cx + radius + gap + sideBox / 2, cy),
      2 => Offset(cx, cy + radius + 20),
      _ => Offset(cx - radius - gap - sideBox / 2, cy),
    };
    return Positioned(
      left: at.dx - boxW / 2,
      top: at.dy - 12,
      child: SizedBox(
        width: boxW,
        // softWrap: false with maxLines: 1 inside a fixed width CLIPPED a long
        // category name mid-word - «معلومات عامة» read as «معلومات», which is a
        // different category, not a truncated one. Scaling down keeps the whole
        // name; the alternative the page uses (ellipsis) would still be a name
        // the player cannot read.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
          group.full,
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          // The four names are the only text in the top two thirds, so they are
          // set at the app's primary text colour and its heavy weight rather
          // than as a brass watermark: cream on ink is > 15:1, and w800 holds up
          // at 19 on a phone in a lit room where a thin gold on near-black does
          // not.
          style: AppTypography.textTheme.titleLarge?.copyWith(
            color: AppColors.cream.withValues(alpha: t),
            height: 1.2,
          ),
          ),
        ),
      ),
    );
  }

  Widget _glass(double fill) {
    // The glass arrives on its own beat, and it arrives as glass - a faint wall
    // and its highlight - not as a wireframe outline.
    // The glass lands *before* the pour, and it has to be visible while empty:
    // a beat labelled "the glass arrives" with nothing in the frame is a beat
    // where nothing happens, and then the tea appears out of nowhere.
    final double appear = _beat(widget.short ? 0.14 : 0.19, widget.short ? 0.24 : 0.29);
    final double level = (widget.rows / 3).clamp(0.05, 1.0) * fill;
    // The tea keeps moving after it is poured: a slow settle under the surface,
    // which is also what stops the hold from being a freeze.
    final double settle = _beat(widget.short ? 0.74 : 0.62, 1.0);
    final double ripple = math.sin(settle * math.pi * 3) * 0.012 * (1 - settle);
    // A settle, not a pop: it drops the last two pixels into place.
    final double settleIn = _beat(widget.short ? 0.14 : 0.19, widget.short ? 0.30 : 0.36);
    return Opacity(
      opacity: appear,
      child: Transform.translate(
        offset: Offset(0, -10 * (1 - settleIn)),
        child: Transform.scale(
          scale: 0.97 + 0.03 * settleIn,
          child: CustomPaint(
            size: const Size(96, 118),
            painter: _GlassPainter(level: (level + ripple).clamp(0.0, 1.0)),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- beat 4: title

  Widget _title() {
    final double t = _beat(0.58, 0.82, curve: AppMotion.spring);
    // The rule under the title draws itself across the hold, so the last second
    // of the intro is still moving instead of sitting still like a hung screen.
    final double rule = _beat(0.80, 0.96, curve: AppMotion.emphasized);
    return Opacity(
      opacity: t.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: 0.94 + 0.06 * t,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            // The payoff frame: the title is the largest thing on the screen,
            // centred, with the ring above it and the counter under it.
            Text(
              QuizStrings.setupTitle,
              textAlign: TextAlign.center,
              style: AppTypography.textTheme.displayLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${QuizStrings.categories(widget.picked)} · '
              '${QuizStrings.rows(widget.rows)}',
              style: AppTypography.textTheme.labelSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 2,
              width: 140 * rule,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.brass.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The brass wheel: a ring drawn from the top, clockwise, with a tick at each of
/// the four stations.
class _WheelPainter extends CustomPainter {
  const _WheelPainter({required this.sweep});

  final double sweep;

  @override
  void paint(Canvas canvas, Size size) {
    if (sweep <= 0) {
      return;
    }
    final Offset centre = size.center(Offset.zero);
    final double radius = size.shortestSide * 0.386;
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: radius),
      -1.5708,
      6.2832 * sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = AppColors.brass.withValues(alpha: 0.8),
    );
    final Paint tick = Paint()
      ..strokeWidth = 1.2
      ..color = AppColors.brass.withValues(alpha: 0.45 * sweep);
    for (int i = 0; i < 4; i++) {
      final double a = -1.5708 + i * 1.5708;
      final Offset dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(centre + dir * (radius - 7), centre + dir * (radius - 1), tick);
    }
  }

  @override
  bool shouldRepaint(_WheelPainter oldDelegate) => oldDelegate.sweep != sweep;
}

/// Tea in a glass, drawn rather than assembled from rectangles.
///
/// The details are the whole point: amber-brown liquid, lighter at the surface
/// where the lamp reaches it and deep towards the base, a meniscus line where
/// the tea meets the glass, a rim that catches the light, a highlight down one
/// wall, and a base thicker than the walls.
class _GlassPainter extends CustomPainter {
  const _GlassPainter({required this.level});

  final double level;

  Path _outer(Size s) {
    final double w = s.width;
    final double h = s.height;
    return Path()
      ..moveTo(w * 0.10, h * 0.06)
      ..lineTo(w * 0.90, h * 0.06)
      ..lineTo(w * 0.78, h * 0.88)
      ..quadraticBezierTo(w * 0.5, h * 0.99, w * 0.22, h * 0.88)
      ..close();
  }

  Path _inner(Size s) {
    final double w = s.width;
    final double h = s.height;
    // Inset walls, and a base that sits higher than the outside bottom, which
    // is what gives a real glass its thick foot.
    return Path()
      ..moveTo(w * 0.155, h * 0.09)
      ..lineTo(w * 0.845, h * 0.09)
      ..lineTo(w * 0.735, h * 0.845)
      ..quadraticBezierTo(w * 0.5, h * 0.925, w * 0.265, h * 0.845)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Path outer = _outer(size);
    final Path inner = _inner(size);

    // The glass itself: a very faint wall, so the shape is present without
    // reading as a wireframe.
    // An empty glass in a dark room shows you almost nothing, and that is the
    // point of the beat: you notice it is there, and then it fills. So there is
    // no silhouette - an outline of an object is a drawing of an object. What
    // glass actually does is the three marks below.
    //
    // The body edge only appears as the tea does: the liquid gives the shape.
    if (level > 0.01) {
      canvas.drawPath(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = AppColors.cream.withValues(alpha: 0.10 + 0.30 * level),
      );
    }
    // The rim: a thick edge catching the light straight on.
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.10, size.height * 0.06)
        ..lineTo(size.width * 0.90, size.height * 0.06),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..color = AppColors.cream.withValues(alpha: 0.70),
    );
    // One wall, not two: a highlight down one side only, fading toward the foot.
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.205, size.height * 0.14)
        ..lineTo(size.width * 0.285, size.height * 0.80),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            AppColors.cream.withValues(alpha: 0.30),
            AppColors.cream.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTRB(0, size.height * 0.14, size.width, size.height * 0.80)),
    );
    // The foot: a tea glass has a real base, and it is the second thing the light
    // finds.
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.22, size.height * 0.88)
        ..quadraticBezierTo(
          size.width * 0.5,
          size.height * 0.99,
          size.width * 0.78,
          size.height * 0.88,
        ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..color = AppColors.cream.withValues(alpha: 0.55),
    );

    if (level > 0.01) {
      canvas.save();
      canvas.clipPath(inner);
      final double top = size.height * (1 - level) * 0.93 + size.height * 0.09;
      // Liquid: lighter at the surface, deep at the foot.
      canvas.drawRect(
        Rect.fromLTRB(0, top, size.width, size.height),
        Paint()
          // Three stops, not two: a single amber-to-brown ramp reads as one
          // flat colour at this size. The lit band under the surface and the
          // near-black foot are what make it tea rather than a bucket.
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              AppColors.teaSurface,
              AppColors.teaAmber,
              AppColors.teaAmberDeep,
              AppColors.teaDeep,
            ],
            stops: <double>[0, 0.18, 0.62, 1],
          ).createShader(Rect.fromLTRB(0, top, size.width, size.height)),
      );
      // The surface: a lit ellipse, the one place the tea is translucent.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width / 2, top),
          width: size.width * 0.69,
          height: size.height * 0.055,
        ),
        Paint()..color = AppColors.teaSurface.withValues(alpha: 0.95),
      );
      // Meniscus: a thin darker line where the tea climbs the glass.
      canvas.drawLine(
        Offset(size.width * 0.155, top),
        Offset(size.width * 0.845, top),
        Paint()
          ..color = AppColors.teaAmberDeep.withValues(alpha: 0.9)
          ..strokeWidth = 1.4,
      );
      canvas.restore();
    }

    // Highlight down the left wall: the light the glass bends.
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.22, size.height * 0.13)
        ..quadraticBezierTo(
          size.width * 0.19,
          size.height * 0.5,
          size.width * 0.29,
          size.height * 0.82,
        ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..color = AppColors.cream.withValues(alpha: 0.34),
    );

    // The rim: a bright line across the top, brightest where the lamp is.
    canvas.drawLine(
      Offset(size.width * 0.10, size.height * 0.06),
      Offset(size.width * 0.90, size.height * 0.06),
      Paint()
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..color = AppColors.cream.withValues(alpha: 0.55),
    );
    canvas.drawLine(
      Offset(size.width * 0.10, size.height * 0.06),
      Offset(size.width * 0.44, size.height * 0.06),
      Paint()
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = AppColors.cream.withValues(alpha: 0.75),
    );

    // The foot: the thick base, drawn last so it sits under the liquid.
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.22, size.height * 0.88)
        ..quadraticBezierTo(
          size.width * 0.5,
          size.height * 0.99,
          size.width * 0.78,
          size.height * 0.88,
        ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round
        ..color = AppColors.cream.withValues(alpha: 0.34),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter oldDelegate) => oldDelegate.level != level;
}
