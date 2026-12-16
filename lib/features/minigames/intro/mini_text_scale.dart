import 'package:flutter/widgets.dart';

/// The reader's text scale, capped only where a board cannot hold it.
///
/// A board that caps its own scale is making a decision about someone's
/// accessibility setting, so the values live here rather than in each screen:
/// one file to read, one place to change, and no board quietly inventing its own
/// number. An entry is only justified when the board has been measured at that
/// scale and throws above it - never to make a layout comfortable.
///
/// Measured 2026-12-16, 412x915, longest content in each game's bank, round
/// started and settled:
///   bus, road, tf, buzz, bid, who: no exception at 1.0, 1.3 or 1.5 -> no entry.
///   turn («السلسلة» and «الذكر بالدور»): no exception at 1.25, overflowed the
///     play column at 1.3 -> capped at 1.25.
///
/// What would let turn's entry go: the play column sharing its flex between the
/// header and the two halves instead of the header taking it with an Expanded.
const Map<String, double> kMiniTextScaleCaps = <String, double>{'turn': 1.25};

/// [child] with the reader's text scale capped for [boardId], if that board has
/// a cap. A board with no entry keeps the reader's setting untouched.
Widget miniTextScaled({required String boardId, required Widget child}) {
  final double? cap = kMiniTextScaleCaps[boardId];
  if (cap == null) {
    return child;
  }
  return MediaQuery.withClampedTextScaling(maxScaleFactor: cap, child: child);
}
