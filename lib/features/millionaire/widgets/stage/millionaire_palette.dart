import 'package:material_ui/material_ui.dart';

/// The studio's own palette, page 1 of the design. It is not the app's warm
/// room: this mode is a night studio under stage light, and the two never mix.
abstract final class MillionairePalette {
  static const Color beamBlue = Color(0xFF65C8FF);
  static const Color beamViolet = Color(0xFFC080FF);
  static const Color ink = Color(0xFF060822);
  static const Color navy = Color(0xFF101336);
  static const Color studio = Color(0xFF34358A);
  static const Color amber = Color(0xFFF9BC53);
  static const Color amberLit = Color(0xFFFFE6A7);
  static const Color gold = Color(0xFFFFD479);
  static const Color cream = Color(0xFFF5EFE3);
  static const Color dim = Color(0xFF9FB0D0);
  static const Color coral = Color(0xFFE4593F);

  /// The design page's «أخضر هادي #4FAF82». The correct answer is the most
  /// important signal on the screen, and the earlier darker pair read as moss
  /// rather than as right; the darkness belongs to the room, not to the signal.
  static const Color green = Color(0xFF07513F);
  static const Color greenLit = Color(0xFF10765A);

  // ---- the set: shadows, the floor, the glow
  //
  // Everything below is a colour the mode actually paints. They live here so a
  // widget never writes a hex: the palette is the one place a colour is chosen,
  // and the one file the repo's colour check lets a hex exist in.
  static const Color titleShadow = Color(0xB3000000);
  static const Color chequeShadow = Color(0xCC000000);
  static const Color castShadow = Color(0x99000000);
  static const Color labelShadow = Color(0x8C000000);

  /// The studio floor under the band: bright at the wall, night at the front.
  static const Color floorTop = Color(0xFF493AA4);
  static const Color floorMid = Color(0xFF241F62);
  static const Color floorBottom = Color(0xFF0A1020);

  /// The ambient glow: amber that fades to nothing.
  static const Color amberGlow = Color(0x29F9BC53);
  static const Color amberGlowOff = Color(0x00F9BC53);

  /// The LED wall's own light, and the two states it fades between.
  static const Color white = Color(0xFFFFFFFF);
  static const Color whiteOff = Color(0x00FFFFFF);
  static const Color whiteFaint = Color(0x59FFFFFF);

  // ---- the rail
  static const Color railEdgeFade = Color(0xB3060822);
  static const Color railBorder = Color(0x33F9BC53);

  // ---- the plates
  static const Color plateProminentTop = Color(0xFF3E55B0);
  static const Color plateProminentBottom = Color(0xFF211E65);
  static const Color plateIdleTop = Color(0xFF273773);
  static const Color plateIdleBottom = Color(0xFF100F32);
  static const Color plateWrongTop = Color(0xFF692438);
  static const Color plateWrongBottom = Color(0xFF351329);
  static const Color plateWrongInk = Color(0xFFFFD3C5);

  /// Dark ink on an amber face: the chosen plate, the «نهائي» pill, the current
  /// rung's amount.
  static const Color onAmber = Color(0xFF20160A);

  /// The bevel where a face meets its rim.
  static const Color bevelTop = Color(0xCCFFF6DE);
  static const Color bevelBottom = Color(0x66000000);

  // ---- the medals
  static const Color medalFaceTop = Color(0x66FFF0CD);
  static const Color medalFaceGlow = Color(0x1AF9BC53);
  static const Color medalFaceBottom = Color(0xF2101336);
  static const Color medalRimOn = Color(0x4DFFF6DE);
  static const Color medalRimOff = Color(0x00FFF6DE);

  // ---- the host's bubble
  static const Color bubbleInk = Color(0xFF131C33);
  static const Color bubbleCaptionInk = Color(0xFF475467);

  // ---- the parallax probes
  //
  // The parallax test paints each layer a known colour and samples the result.
  // The probes are colours of the mode, so they live here too, and a probe that
  // drifts away from the layer it names fails in the palette rather than in a
  // hex somewhere in a test.
  static const Color parallaxProbeMid = Color(0xFF2F8073);
  static const Color parallaxProbeNear = Color(0xFFD3A85B);
  static const Color parallaxProbeInk = Color(0xFF0B0908);
}

/// The mode's type scale, in one place.
///
/// A size at a call site is a number nobody can review: eleven raw sizes in
/// eleven widgets are eleven decisions that look like one. The scale is a ladder of
/// named steps, and the step a piece of text takes is a decision that can be
/// read in the widget.
///
/// The numbers are the ones the screens already paint, to the pixel: this file
/// moved them, it did not tune them.
abstract final class MillionaireType {
  /// The smallest label on the set: the backdrop's and the glow's own notes.
  static const double micro = 9;

  /// A quiet caption: the host bubble's screen-reader line, the card's note.
  static const double caption = 10;

  /// A label that is read, not scanned: the rail's header, the share badge.
  static const double label = 11;

  /// The medal row's name under the coin.
  static const double labelStrong = 11.5;

  /// Body text inside a plate: a choice, the bubble's answer pills.
  static const double body = 12;

  /// The host's line in the bubble: the largest text inside a plate.
  static const double bodyLarge = 13;

  /// A probe in the parallax test, which paints its own label.
  static const double probe = 14;
}
