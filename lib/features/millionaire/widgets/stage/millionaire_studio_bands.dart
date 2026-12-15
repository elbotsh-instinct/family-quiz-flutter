import 'package:material_ui/material_ui.dart';

/// The five light states the studio renders, and which rungs use which.
///
/// The ladder is 15 rungs and the studio delivers five bands, one per three
/// rungs: 1–3, 4–6, 7–9, 10–12, 13–15. The mapping lives here so a lane cannot
/// invent a sixth state or a different split in a widget.
abstract final class MillionaireStudioBands {
  /// How many rungs share one band.
  static const int rungsPerBand = 3;

  /// The five bands, darkest first: the light climbs with the ladder.
  static const int count = 5;

  /// The frames that are rendered and wired. A band that is not here falls back
  /// to the last one that is, so a delivery never shows a blank stage while the
  /// studio is still rendering - and the fallback is visible in one place.
  static const Map<int, String> paths = <int, String>{
    1: 'assets/millionaire/studio-band-01.png',
    2: 'assets/millionaire/studio-band-02.png',
    3: 'assets/millionaire/studio-band-03.png',
    4: 'assets/millionaire/studio-band-04.png',
    5: 'assets/millionaire/studio-band-05.png',
  };

  /// Bands the studio still owes. Not an excuse to draw a stand-in: the stage
  /// keeps the last rendered band until the real frame lands.
  static const List<int> pending = <int>[];

  /// Which band a rung belongs to, counted from 1.
  static int bandOf(int rung) => ((rung - 1) ~/ rungsPerBand).clamp(0, count - 1) + 1;

  /// The picture for a rung: its own band if it is rendered, otherwise the
  /// highest rendered band at or below it.
  static String? pathFor(int rung) {
    for (int band = bandOf(rung); band >= 1; band--) {
      final String? path = paths[band];
      if (path != null) {
        return path;
      }
    }
    return null;
  }
}

/// Keeps the import used in this file's own tests.
const Alignment kBandAnchorTop = Alignment.topCenter;
