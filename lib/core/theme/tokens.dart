import 'package:material_ui/material_ui.dart';

/// Colour tokens for the whole app.
abstract final class AppColors {
  // Base surfaces, darkest to lightest.
  static const Color ink = Color(0xFF080F19);
  static const Color inkSoft = Color(0xFF101828);
  static const Color surface = Color(0xFF142232);
  static const Color surfaceRaised = Color(0xFF1B2D41);
  static const Color surfaceHigh = Color(0xFF253B50);

  // Text.
  static const Color cream = Color(0xFFFFF3DB);
  static const Color creamDim = Color(0xFFD8DCE2);
  static const Color creamMuted = Color(0xFFACBAC8);

  // Brass — the primary accent (lamps, medals, borders that matter).
  static const Color brass = Color(0xFFF2BC63);
  static const Color brassDeep = Color(0xFFB68C49);
  static const Color brassSoft = Color(0xFFFFE0A3);

  // Mode accents.
  static const Color clay = Color(0xFFF28268);
  static const Color sapphire = Color(0xFF72A8F8);
  static const Color teal = Color(0xFF56CEB4);

  // Tea in a glass: amber-brown, because tea is not a coral trapezoid. Light at
  // the surface where the lamp reaches it, deep where the glass is thick.
  static const Color teaAmber = Color(0xFFB9722A);
  static const Color teaAmberDeep = Color(0xFF6B3710);
  static const Color teaSurface = Color(0xFFD99551);

  // Semantic.
  static const Color success = Color(0xFF4F9E6A);
  static const Color danger = Color(0xFFC24B45);
  static const Color warning = Color(0xFFD99A3D);

  // Fixed values the theme needs but that are not part of the palette story.
  static const Color transparent = Color(0x00000000);
  static const Color onBrass = Color(0xFF1A1206);
  static const Color tealDeep = Color(0xFF1D3833);
  static const Color brassWash = Color(0x1AF2BC63);
  static const Color creamWash = Color(0x0FFFF3DB);
  static const Color brassGlow = Color(0x66F2BC63);
  static const Color vignette = Color(0x52000000);

  /// Ink at zero alpha, for gradient stops that fade a surface out. Named
  /// rather than written as a raw hex so the fade matches the background exactly.
  static const Color inkClear = Color(0x00080F19);

  /// The family row's edge mask. A ShaderMask reads only alpha, so these are
  /// white on purpose: full white paints the row, zero hides it.
  static const Color maskClear = Color(0x00FFFFFF);
  static const Color maskSolid = Color(0xFFFFFFFF);
  static const Color maskSoft = Color(0xD9FFFFFF);

  /// The deepest tea, at the foot of the glass in the intro.
  static const Color teaDeep = Color(0xFF3A1C06);

  // The quiz board's glaze: one tonal family, three depths, so a 10/20/30 tile
  // reads as the same piece of fired clay under different strengths instead of
  // three traffic lights. Value rises with depth; the points stay the same
  // cream on all three.
  static const Color glazeLight = Color(0xFF15595B);
  static const Color glazeMid = Color(0xFF27477C);
  static const Color glazeDeep = Color(0xFF753E49);

  /// A played cell: the tile turned over. Barely a colour at all, because the
  // hole the piece left is what the eye should read.
  static const Color glazePlayed = Color(0xFF101C28);

  /// A cell one team has played and the other has not: quiet, but the
  /// points have to stay readable, because the other team can still take it.
  static const Color glazeClosed = Color(0xFF243041);

  // Lines and washes.
  static const Color hairline = Color(0x1FFFF3DB);
  static const Color hairlineStrong = Color(0x38FFF3DB);
  static const Color scrim = Color(0xB3000000);
  static const Color shadow = Color(0x99000000);
}

abstract final class AppSpacing {
  // The ladder. Phase 2 fixes one grid for spacing and every new value is a rung
  // on it: 4, 8, 12, 16, 20, 24, 32, 40, 48. The audit found ten text sizes on
  // one screen because nothing said which numbers were allowed; this says.
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s48 = 48;

  // The names the tree already uses. Each one keeps the value it always had, so
  // nothing moves; 2B and 2C migrate call sites onto the rungs above. `xxs` and
  // `jumbo` are deliberately off the ladder (a hairline gap and a hero gap) and
  // are the only two that are.

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
  static const double jumbo = 64;

  /// Standard screen gutter on a phone.
  static const double gutter = 20;
}

abstract final class AppRadius {
  // Radii on the same grid as spacing, so a corner and the gap beside it come
  // from one set of numbers. The four named values below are the tuned ones the
  // screens ship with; they stay, and new work takes a rung.
  static const double r8 = 8;
  static const double r12 = 12;
  static const double r16 = 16;
  static const double r24 = 24;
  static const double r32 = 32;

  static const double sm = 10;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double pill = 999;
}

/// The type ladder: the six sizes a screen is allowed to speak in.
///
/// The audit measured ten distinct sizes on the quiz setup screen and twelve on
/// the board, which is what happens when every screen picks its own number. The
/// ladder is the answer, and 2.5 is the sub-phase that moves the `TextTheme`
/// onto it. Nothing reads these yet on purpose: rewiring the theme in 2A would
/// have changed every screen and every golden before a single layout was fixed.
///
/// The mapping 2.5 executes, one line per current style:
///
///   displayLarge 40 -> display       headlineLarge 26 -> screenTitle
///   displayMedium 30 -> display      headlineMedium 22 -> screenTitle
///   titleLarge 19 -> sectionHeader   titleMedium 16.5 -> sectionHeader
///   bodyLarge 16 -> body             bodyMedium 14.5 -> body
///   labelLarge 15 -> button          bodySmall 13 -> caption
///   labelMedium 13 -> caption        labelSmall 11.5 -> caption
///
/// Arabic needs the height: under 1.35 the descenders of one line touch the
/// next, and letter spacing stays zero because Arabic is connected script.
abstract final class AppType {
  static const double caption = 12;
  static const double body = 16;

  /// A button reads at body size and carries its weight instead: a seventh
  /// number for "slightly bigger than body" is how a screen ends up with ten.
  static const double button = body;
  static const double sectionHeader = 20;
  static const double question = 24;
  static const double screenTitle = 32;
  static const double display = 40;

  /// Line heights, paired with the sizes above. One function so a caller
  /// cannot take a size and invent its own leading.
  static double heightOf(double size) {
    if (size >= display) {
      return 1.2;
    }
    if (size >= screenTitle) {
      return 1.3;
    }
    if (size >= question) {
      return 1.45;
    }
    if (size >= sectionHeader) {
      return 1.4;
    }
    if (size >= button) {
      return 1.4;
    }
    return 1.55;
  }

  /// Every rung, low to high. The one list a test and a picker both read.
  static const List<double> ladder = <double>[
    caption,
    body,
    sectionHeader,
    question,
    screenTitle,
    display,
  ];
}

/// The dense scale: four rungs for surfaces that have to fit a 320 screen
/// without scrolling. Board tiles, counters, badges and team cards live here.
///
/// The rule, one sentence: the dense scale may be used only on a surface that
/// has to fit a 320 screen without scrolling, and anywhere with room uses the
/// six-rung [AppType] ladder instead.
///
/// The floor is 12 and it is 12 because this is Arabic. At 10 or 10.5 the dots
/// and the diacritics stop resolving on a 320 phone: that is a legibility
/// defect, the same class as text running off the edge, not a tight-but-fine
/// choice. Nothing a player has to read sits below this.
abstract final class AppDense {
  static const double small = 12;
  static const double medium = 14;
  static const double large = 16;
  static const double title = 20;

  static const List<double> rungs = <double>[small, medium, large, title];

  static const double floor = small;
}

/// Snaps a style to the nearest rung of the six-rung ladder.
///
/// The theme's own styles sit between the rungs (19, 16.5, 14.5, 15, 13, 11.5)
/// and a screen written on them carries a dozen sizes. This maps a style onto
/// the ladder and pairs it with the ladder's leading, so a screen says "this is
/// a title" instead of "this is 19".
abstract final class AppTypeSnap {
  static TextStyle? of(TextStyle? style) {
    if (style == null) {
      return null;
    }
    final double size = style.fontSize ?? AppType.body;
    double rung = AppType.ladder.first;
    for (final double candidate in AppType.ladder) {
      if ((candidate - size).abs() < (rung - size).abs()) {
        rung = candidate;
      }
    }
    return style.copyWith(fontSize: rung, height: AppType.heightOf(rung));
  }
}

abstract final class AppMotion {
  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration base = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration entrance = Duration(milliseconds: 520);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuint;
  static const Curve spring = Curves.easeOutBack;
}

abstract final class AppShadows {
  /// Soft lift under a card sitting on a dark table.
  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(color: AppColors.shadow, blurRadius: 24, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x14FFFFFF), blurRadius: 1, offset: Offset(0, 1)),
  ];

  static const List<BoxShadow> raised = <BoxShadow>[
    BoxShadow(color: AppColors.shadow, blurRadius: 40, offset: Offset(0, 18)),
  ];
}

abstract final class AppGradients {
  /// The room: warm floor light at the bottom, deeper night at the top.
  static const LinearGradient room = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0xFF11263A), Color(0xFF09121F), Color(0xFF122834)],
    stops: <double>[0, 0.55, 1],
  );

  /// Lamp pool behind the header.
  static const RadialGradient lamp = RadialGradient(
    colors: <Color>[Color(0x33F2BC63), Color(0x000D0B0A)],
    stops: <double>[0, 1],
  );

  /// Cool bounce from the far side of the room, so the dark is not flat.
  static const RadialGradient bounce = RadialGradient(
    colors: <Color>[Color(0x1456CEB4), Color(0x00000000)],
    stops: <double>[0, 1],
  );

  /// Sheen across the top of a raised card.
  static const LinearGradient cardSheen = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0xFF24374A), Color(0xFF142031)],
  );
}
