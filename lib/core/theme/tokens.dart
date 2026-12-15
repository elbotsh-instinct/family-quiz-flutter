import 'package:material_ui/material_ui.dart';

/// Colour tokens for the whole app.
///
/// One theme only: a warm, lamp-lit room at night. Nothing here is a generic
/// Material grey — every neutral carries a little red/yellow so screens read as
/// wood, brass and lamplight rather than as a dashboard.
///
/// Rules for every agent working in this tree:
///  * never write a raw `Color(0x...)` outside this file;
///  * never use `Colors.*` in a widget;
///  * if a shade is missing, add a named token here instead of a one-off hex.
abstract final class AppColors {
  // Base surfaces, darkest to lightest.
  static const Color ink = Color(0xFF0B0908);
  static const Color inkSoft = Color(0xFF12100E);
  static const Color surface = Color(0xFF1B1613);
  static const Color surfaceRaised = Color(0xFF241D18);
  static const Color surfaceHigh = Color(0xFF2C231C);

  // Text.
  static const Color cream = Color(0xFFF4E9D8);
  static const Color creamDim = Color(0xFFCDBCA4);
  static const Color creamMuted = Color(0xFF9C8B76);

  // Brass — the primary accent (lamps, medals, borders that matter).
  static const Color brass = Color(0xFFD3A85B);
  static const Color brassDeep = Color(0xFF9A7434);
  static const Color brassSoft = Color(0xFFF0D8A6);

  // Mode accents.
  static const Color clay = Color(0xFFC1553F);
  static const Color sapphire = Color(0xFF3C6DB0);
  static const Color teal = Color(0xFF2F8073);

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
  static const Color brassWash = Color(0x1AD3A85B);
  static const Color creamWash = Color(0x0FF4E9D8);
  static const Color brassGlow = Color(0x66D3A85B);
  static const Color vignette = Color(0x52000000);

  /// Ink at zero alpha, for gradient stops that fade a surface out. Named
  /// rather than written as a raw hex so the fade matches the background exactly.
  static const Color inkClear = Color(0x000B0908);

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
  static const Color glazeLight = Color(0xFF3B2D22);
  static const Color glazeMid = Color(0xFF4B3424);
  static const Color glazeDeep = Color(0xFF5E3A27);

  /// A played cell: the tile turned over. Barely a colour at all, because the
  // hole the piece left is what the eye should read.
  static const Color glazePlayed = Color(0xFF171310);

  /// A cell one team has played and the other has not: quiet, but the
  /// points have to stay readable, because the other team can still take it.
  static const Color glazeClosed = Color(0xFF2A2019);

  // Lines and washes.
  static const Color hairline = Color(0x1FF4E9D8);
  static const Color hairlineStrong = Color(0x38F4E9D8);
  static const Color scrim = Color(0xB3000000);
  static const Color shadow = Color(0x99000000);
}

/// Spacing scale, 4pt based. Use these, never bare numbers, so three agents'
/// screens share one rhythm.
abstract final class AppSpacing {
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
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double pill = 999;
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
    colors: <Color>[Color(0xFF1A120C), Color(0xFF130D09), Color(0xFF221609)],
    stops: <double>[0, 0.55, 1],
  );

  /// Lamp pool behind the header.
  static const RadialGradient lamp = RadialGradient(
    colors: <Color>[Color(0x33D3A85B), Color(0x000D0B0A)],
    stops: <double>[0, 1],
  );

  /// Cool bounce from the far side of the room, so the dark is not flat.
  static const RadialGradient bounce = RadialGradient(
    colors: <Color>[Color(0x142F8073), Color(0x00000000)],
    stops: <double>[0, 1],
  );

  /// Sheen across the top of a raised card.
  static const LinearGradient cardSheen = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0xFF2A221C), Color(0xFF1E1815)],
  );
}
