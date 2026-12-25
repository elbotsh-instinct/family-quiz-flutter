import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/screen_frame.dart';
import 'package:family_quiz/core/widgets/screen_placeholder.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_harness.dart';

/// The enforcement the frame cannot do by convention.
///
/// Three lanes independently built a screen that filled the top of a tall phone
/// and left the rest empty, and each of them would have passed any test they
/// wrote for themselves. So a screen's own test calls this: it measures the
/// rendered height of the content against the band it was given, and fails when
/// the content occupies less than [AppFrame.filledShare] of it.
///
/// A screen that genuinely has one small element and wants it centred opts in
/// with `align: FrameAlign.center`, and this says so out loud instead of
/// silently passing: the opt-in is the decision, and it should be visible in the
/// test output as well as in review.
///
/// **This is a floor, not a proof of density.** It measures the card against the
/// band, not the content against the card. A lane can pass it by stretching an
/// empty card: a 723 px card holding one label, one question and one number is
/// very nearly what the frame demo does. A green fill check means the screen is
/// not wasting the phone's height, and nothing more. It is a dead-space alarm,
/// so do not read it as a finished screen.
void expectFrameFilled(WidgetTester tester, {double share = AppFrame.filledShare}) {
  final ScreenFrame frame = tester.widget<ScreenFrame>(find.byType(ScreenFrame));
  if (frame.align == FrameAlign.center) {
    debugPrint('screen_frame: content is centred on purpose, fill check skipped');
    return;
  }
  if (frame.scrolls) {
    // A scrolling band can only hand its child a minimum height, so the
    // measurement below would read the wrapper and pass an empty card. Say so
    // rather than reporting a green that means nothing: the pixel scan is the
    // guard for these screens.
    debugPrint('screen_frame: the band scrolls, fill check skipped (use the pixel scan)');
    return;
  }

  final Size band = tester.getSize(find.byKey(ScreenFrame.bandKey));
  final Size content = tester.getSize(find.byKey(ScreenFrame.contentKey));
  expect(
    content.height,
    greaterThanOrEqualTo(band.height * share),
    reason:
        'the content uses ${(content.height / band.height * 100).toStringAsFixed(0)}% of its '
        'band (${content.height.toStringAsFixed(0)} of ${band.height.toStringAsFixed(0)} px). '
        'Either let the card grow to the band, or opt into FrameAlign.center by name.',
  );
}

/// Where [pumpForScan] puts the boundary the pixel scan reads.
const Key frameScanKey = Key('frame.pixel_scan');

/// Pumps [child] inside the boundary the pixel scan reads.
Future<void> pumpForScan(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(RepaintBoundary(key: frameScanKey, child: child));
  // Some screens never settle: a spinner while an image decodes, an idle
  // animation, a clock. Settling is the right first attempt because it lets
  // images finish, and a fixed pump is the honest fallback when it cannot.
  try {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 3),
    );
  } on FlutterError {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }
  // Pictures are part of what the player sees. Without this a screen that is
  // still showing its spinner paints a 300px box of background and the scan
  // reports the loading state as an empty screen.
  try {
    await settleImages(tester);
  } on Object {
    // No images in the tree, or nothing to decode: the scan still works.
  }
}

/// The chrome's own pixels, with nothing in the content slot.
///
/// The scan cannot compare against a flat colour: the app's chrome paints a
/// gradient over the whole screen, so no row equals [AppColors.ink] and a
/// flat-colour check would report every screen as full. So the reference is the
/// same chrome painted empty, and a row counts as bare when it matches that
/// row. That survives a gradient, a vignette and a texture, and it still fails
/// an empty screen.
@immutable
class BareChrome {
  const BareChrome._(this._pixels, this.width, this.height);

  final Uint8List _pixels;
  final int width;
  final int height;
}

/// Paints [chromeWithoutContent] - the screen's real chrome with an empty
/// content slot - and keeps its pixels as the reference.
Future<BareChrome> captureBareChrome(WidgetTester tester, Widget chromeWithoutContent) async {
  await pumpForScan(tester, chromeWithoutContent);
  final (Uint8List, int, int) shot = await _capture(tester);
  return BareChrome._(shot.$1, shot.$2, shot.$3);
}

/// When true, the scan prints every bare run it found, not just the longest.
bool debugPrintRuns = false;

/// The other half of the frame guard: fails when too much of the screen shows
/// nothing but the chrome.
///
/// [expectFrameFilled] measures the content against the band, so a lane can
/// satisfy it by stretching an empty card: the card is the band, the band is
/// used, and the middle of the card is still nothing. This reads the pixels and
/// asks the question a constraint cannot answer: how much of the screen shows
/// nothing at all.
///
/// It counts EVERY bare row, not the longest run of them. The longest run was
/// the first version and it failed open: the chain screen at 412x915 carries
/// 33% void across five separate bands and its longest single band is 13%, so
/// it passed a 15% limit while a third of the phone was empty. A guard that
/// measures the worst single instance of a defect cannot see a screen made of
/// them.
///
/// A row counts as bare when it matches the empty chrome within [tolerance] per
/// channel, not when it matches exactly. Exact equality was the second way this
/// failed open: a screen that paints its own background differs from the
/// reference in the first pixel, so every row counted as content and the screen
/// passed completely.
///
/// It prints its fill ratio on its own line, pass or fail, so a green says what
/// it measured instead of only that it was happy: a guard whose number nobody
/// ever reads is a guard nobody can check.
///
/// [share] is 0.30 because the metric changed. While this counted the LONGEST
/// bare run, 0.15 was the limit and a screen with one 119px band under it passed
/// with a third of the phone empty. Counting the SUM of bare rows measures a
/// different number, and on that number every screen with ordinary spacing reads
/// 17.8% to 27.3% - bands of 29 to 76px, which is spacing, not a void. So 0.30 is
/// a recalibration to the metric, not a concession: it leaves the scan as the
/// coarse second opinion beside the geometry guard, and a genuinely empty screen
/// still fails it by a wide margin (the mode placeholder screen reads 81.2% bare,
/// and test/visual/empty_gap_guard_test.dart proves the shape on a synthetic one).
///
/// It measures emptiness, not design. A screen that passes can still be dull,
/// and a screen that fails can still be right if the emptiness is the point (a
/// full-bleed backdrop, a centred countdown). A screen that wants the gap says
/// so in a comment next to its own test, the same way [FrameAlign.center] is
/// asked for by name.
///
/// A screen whose emptiness is the design says so at its own call site, by name
/// and with a reason in [deliberate], the way `FrameAlign.center` is asked for:
/// the check still runs and still prints its number, so the day the screen grows
/// a body the number is on the record and the exception can be deleted. There is
/// no default and no global switch, because an exception another screen can
/// inherit by accident is the same defect wearing a hat.
///
/// Pump the screen inside the chrome it really runs in, the warm background and
/// the app's scaffold included. A guard whose own test paints something the app
/// never paints is a guard that reports green and means nothing.
Future<void> expectNoEmptyBand(
  WidgetTester tester,
  BareChrome reference,
  Widget screen, {
  double share = 0.30,
  int tolerance = 4,
  String? deliberate,
}) async {
  await pumpForScan(tester, screen);
  final (Uint8List px, int width, int height) = await _capture(tester);
  expect(
    (width, height),
    (reference.width, reference.height),
    reason: 'the screen and the bare chrome were painted at different sizes',
  );

  bool rowIsBare(int y) {
    for (int x = 0; x < width; x++) {
      final int i = (y * width + x) * 4;
      if ((px[i] - reference._pixels[i]).abs() > tolerance ||
          (px[i + 1] - reference._pixels[i + 1]).abs() > tolerance ||
          (px[i + 2] - reference._pixels[i + 2]).abs() > tolerance) {
        return false;
      }
    }
    return true;
  }

  int bareRows = 0;
  int bestStart = 0;
  int bestLength = 0;
  int runStart = 0;
  int runLength = 0;
  for (int y = 0; y < height; y++) {
    if (rowIsBare(y)) {
      bareRows++;
      if (runLength == 0) {
        runStart = y;
      }
      runLength++;
      if (runLength > bestLength) {
        bestLength = runLength;
        bestStart = runStart;
      }
    } else {
      runLength = 0;
    }
  }

  if (debugPrintRuns) {
    final List<String> runs = <String>[];
    int y = 0;
    while (y < height) {
      if (rowIsBare(y)) {
        final int start = y;
        while (y < height && rowIsBare(y)) {
          y++;
        }
        runs.add('$start..${y - 1} (${y - start}px)');
      } else {
        y++;
      }
    }
    debugPrint('frame scan runs: ${runs.join(', ')}');
  }

  final double bareShare = bareRows / height;
  final double fillShare = 1 - bareShare;
  // Printed on every run, pass or fail: the number is the guard. A green that
  // does not say what it measured is a green nobody can check.
  debugPrint(
    'frame scan: fill ${(fillShare * 100).toStringAsFixed(1)}% '
    '(bare ${(bareShare * 100).toStringAsFixed(1)}%, $bareRows/$height rows; '
    'longest bare run ${bestLength}px at y=$bestStart)',
  );
  if (deliberate != null) {
    debugPrint(
      'frame scan: the emptiness here is deliberate and named at this call site: $deliberate',
    );
    return;
  }
  expect(
    bareShare,
    lessThanOrEqualTo(share),
    reason:
        '$bareRows of $height rows show nothing but the chrome: '
        '${(bareShare * 100).toStringAsFixed(1)}% of the screen empty, over the '
        '${(share * 100).toStringAsFixed(0)}% limit. The longest single band is '
        '${bestLength}px at y=$bestStart, which is why counting the longest one let this '
        'through. That is the room a card should have grown into. Fill it, or opt out in a '
        'comment next to this test if the emptiness is deliberate.',
  );
}

Future<(Uint8List, int, int)> _capture(WidgetTester tester) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(frameScanKey)) as RenderRepaintBoundary;
  final ui.Image image = (await tester.runAsync(boundary.toImage))!;
  final ByteData? data = await tester.runAsync<ByteData?>(
    () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
  );
  // The view's bytes, not the buffer's: a ByteData can start at a non-zero
  // offset, and reading the whole buffer shifts every row index by a constant.
  // That produced a plausible percentage over a band that contradicted the
  // pixels it had just captured.
  final Uint8List pixels = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  return (pixels, image.width, image.height);
}

/// The widest hole a screen may carry, in logical pixels.
///
/// Chosen from the design, not from a broken screen. On the turn screens at
/// 412x915, measured with an honest box list, the widest gap is 61 px and it is
/// the frame's own bottom padding; the spacing between plates is the same order.
/// This sits above both with margin and far below the shape the guard exists
/// for: the auditor's voids are 200 px and up, one hole in the middle of a screen
/// that can still clear a ratio. A screen that wants a bigger deliberate gap
/// raises it by name, the way [FrameAlign.center] is asked for.
const double kMaxEmptyGap = 96;

/// The content of a mini-game screen: every plate, button, chip, token, chain,
/// clock and line of text it draws.
///
/// The caller names its content because only the caller knows what the player is
/// being shown. A box list that leaves out a header or a turn line measures them
/// as empty, and one that leaves out a card calls a full screen a void: both
/// directions produce a number nobody can act on.
/// It counts a surface as content, because a card is content: the player reads a
/// filled panel even when the words on it are short. Counting only the words was
/// the second way the box list lied - it measured the padding inside every card as
/// empty and reported a 106 px hole on a screen whose cards meet there. The room's
/// own backdrop is a surface too, which is why [expectNoEmptyGaps] drops any box
/// that covers the band: a full-bleed backdrop is not content.
Finder miniContentBoxes() => find.byWidgetPredicate(
      (Widget w) =>
          w is MiniPlate ||
          w is MiniAction ||
          w is MiniChip ||
          w is MiniToken ||
          w is MiniChain ||
          w is MiniClock ||
          w is Text ||
          w is DecoratedBox,
      description: 'a plate, a button, a chip, a clock, a line of text or a surface',
    );

/// The space inside [band] that none of [boxes] occupies, measured from the
/// widget tree.
///
/// The pixel guards ask whether what is painted matches a reference. This asks a
/// question with no reference to get wrong: of the height the screen was given,
/// how much does none of its own content occupy?
///
/// It exists because the pixel guard read 100% full on the chain screen at
/// 412x915 - the screen the whole guard was written for - because that screen
/// paints its own backdrop, so nothing matched the empty-chrome reference. A
/// guard that can be satisfied by a screen painting anything at all is not a
/// guard; this one counts geometry, which cannot be painted over.
///
/// [boxes] is the screen's content: what the caller says the player is being
/// shown. Passing only the plates measures the space around the plates as empty,
/// including a header or a turn line that are content too, so a caller that
/// wants the honest number passes every box the screen draws.
///
/// It prints both numbers on every run, pass or fail: the ratio, and the widest
/// single gap with its position - the room a box should have grown into.
///
/// It fails on either. A screen can clear a ratio and still carry one hole: the
/// voids this guard exists for are single bands in the middle of a screen, not a
/// generally airy one. [emptyShare] is 0.15 empty, set from the design: with an
/// honest box list the worst real screen is 5.2% empty, so 0.15 leaves nearly
/// three times margin on the design and still sits under the shape of a real hole
/// (one 200px band is 21.9% empty). A 30% ceiling over screens that measure 5%
/// would be a guard that cannot fail, which is the defect this one exists to
/// remove. [maxGap] comes from the design's own spacing at [kMaxEmptyGap], so
/// neither number is chosen to fit a broken screen.
Future<void> expectNoEmptyGaps(
  WidgetTester tester,
  Finder boxes, {
  Finder? band,
  double emptyShare = 0.15,
  double maxGap = kMaxEmptyGap,
  String? deliberate,
}) async {
  final int count = boxes.evaluate().length;
  expect(count, greaterThan(0), reason: 'the gap check was given no boxes to measure');

  final Finder area = band ?? find.byKey(frameScanKey);
  expect(
    area.evaluate().isNotEmpty,
    isTrue,
    reason: 'the gap check needs the band it measures; pump the screen with pumpForScan first',
  );
  final Rect areaRect = tester.getRect(area);

  final List<Rect> rects = <Rect>[
    for (int i = 0; i < count; i++) tester.getRect(boxes.at(i)),
  ]
      .map(
        (Rect r) => Rect.fromLTRB(
          r.left,
          r.top < areaRect.top ? areaRect.top : r.top,
          r.right,
          r.bottom > areaRect.bottom ? areaRect.bottom : r.bottom,
        ),
      )
      .where((Rect r) => r.height > 0)
      .toList();
  // A box that covers the band is a backdrop, not content. Counting it would
  // make every screen 100% full and the guard vacuous, which is the same fail-open
  // the pixel scan has on a screen that paints its own background.
  final List<Rect> dropped = rects
      .where((Rect r) => r.height >= areaRect.height * 0.9 && r.width >= areaRect.width * 0.9)
      .toList();
  final Set<Rect> backdrop = dropped.toSet();
  rects.removeWhere(backdrop.contains);
  rects.sort((Rect a, Rect b) => a.top.compareTo(b.top));
  expect(rects, isNotEmpty, reason: 'none of the boxes overlap the band they are measured in');

  // Merge the occupied intervals, so two boxes that overlap are not counted
  // twice and a plate sitting inside a card does not hide the card's own gap.
  final List<List<double>> merged = <List<double>>[];
  for (final Rect r in rects) {
    if (merged.isNotEmpty && r.top <= merged.last[1]) {
      if (r.bottom > merged.last[1]) {
        merged.last[1] = r.bottom;
      }
    } else {
      merged.add(<double>[r.top, r.bottom]);
    }
  }
  double covered = 0;
  for (final List<double> iv in merged) {
    covered += iv[1] - iv[0];
  }
  final double empty = areaRect.height - covered;
  final double emptyRatio = empty / areaRect.height;

  double widest = merged.isEmpty ? 0 : merged.first[0] - areaRect.top;
  String widestWhere = 'y=${areaRect.top.toStringAsFixed(0)}..${merged.isEmpty ? areaRect.bottom.toStringAsFixed(0) : merged.first[0].toStringAsFixed(0)}';
  for (int i = 0; i + 1 < merged.length; i++) {
    final double gap = merged[i + 1][0] - merged[i][1];
    if (gap > widest) {
      widest = gap;
      widestWhere =
          'y=${merged[i][1].toStringAsFixed(0)}..${merged[i + 1][0].toStringAsFixed(0)}';
    }
  }
  final double below = merged.isEmpty ? 0 : areaRect.bottom - merged.last[1];
  if (below > widest) {
    widest = below;
    widestWhere = 'y=${merged.last[1].toStringAsFixed(0)}..${areaRect.bottom.toStringAsFixed(0)}';
  }

  debugPrint(
    'gap check: ${((1 - emptyRatio) * 100).toStringAsFixed(1)}% of the '
    '${areaRect.height.toStringAsFixed(0)}px band is content '
    '(${covered.toStringAsFixed(0)}px; empty ${(emptyRatio * 100).toStringAsFixed(1)}%; '
    'widest gap ${widest.toStringAsFixed(0)}px at $widestWhere; '
    'ceilings ${(emptyShare * 100).toStringAsFixed(0)}% empty / '
    '${maxGap.toStringAsFixed(0)}px gap; ${rects.length} boxes'
    '${dropped.isEmpty ? '' : ', ${dropped.length} backdrop box(es) ignored'})',
  );

  if (deliberate != null) {
    debugPrint(
      'gap check: the emptiness here is deliberate and named at this call site: $deliberate',
    );
    return;
  }
  expect(
    emptyRatio,
    lessThanOrEqualTo(emptyShare),
    reason:
        '${(emptyRatio * 100).toStringAsFixed(1)}% of the ${areaRect.height.toStringAsFixed(0)}px '
        'band is empty (${empty.toStringAsFixed(0)}px), over the '
        '${(emptyShare * 100).toStringAsFixed(0)}% limit. The widest gap is '
        '${widest.toStringAsFixed(0)}px at $widestWhere. That is the room a box should have grown '
        'into; the pixel scan cannot see it, because the screen paints its own backdrop.',
  );
  expect(
    widest,
    lessThanOrEqualTo(maxGap),
    reason:
        'the widest gap is ${widest.toStringAsFixed(0)}px at $widestWhere, over the '
        '${maxGap.toStringAsFixed(0)}px ceiling. The ratio alone cannot see this: a screen can '
        'clear it with one hole in the middle, and a hole is the shape the auditor found. '
        'Grow a box into that band, or raise maxGap by name if the gap is deliberate.',
  );
}

/// The third question a screen has to answer: is what is drawn there real?
///
/// [expectFrameFilled] asks whether the band was used. [expectNoEmptyBand] asks
/// whether it was left bare. Neither can see a placeholder: a stand-in drawn as a
/// gradient with a dashed border and a caption is not empty, so the scan passes
/// it, and it is not content, so the player reads a screen that has not arrived.
/// That is what the millionaire play screen shipped, and every guard we had said
/// green.
///
/// So a temporary widget implements [ScreenPlaceholder], and this walks the tree
/// and fails on it, naming the type. A plain `Container` with a drawing inside
/// cannot be caught by any check - which is the reason for the rule rather than
/// for this function.
void expectNoPlaceholder(WidgetTester tester) {
  final Set<Type> found = <Type>{
    for (final Widget widget in tester.allWidgets)
      if (widget is ScreenPlaceholder) widget.runtimeType,
  };
  expect(
    found,
    isEmpty,
    reason:
        'this screen still shows placeholder content: ${found.map((Type t) => t.toString()).join(', ')}. '
        'A stand-in is not content and it is not empty, so no other guard can see it. '
        'Draw the real thing, or make the stand-in a named type that implements ScreenPlaceholder '
        'so this check keeps catching it.',
  );
}

/// How much of a plate's own area is content rather than its background.
///
/// [expectNoEmptyBand] reads rows of pure chrome, so a plate covering half the
/// screen with one line in the middle of it passes: the plate's own surface is
/// not chrome. [expectFrameFilled] measures the card against the band, which a
/// stretched empty card also passes. So this reads the plate's pixels: the plate's
/// background is the colour that covers most of its area, and every pixel that
/// differs from it is content.
///
/// The first version of this check measured the *span* from the top of the
/// tallest thing drawn in the plate to the bottom of the lowest, which a single
/// line of text satisfies: a line near the top and a line near the bottom span
/// the whole card with nothing between them. That is the same shape of mistake as
/// a check that found nothing and passed. Pixels do not have that hole.
///
/// The gate is the longest band inside the plate with nothing in it, over
/// [emptyBandShare] of the plate's height. The ink percentage is printed too, but
/// it cannot be the gate: a plate holding three lines of text at a readable size
/// is 10-28% ink however tightly it is wrapped, because ink is what a glyph
/// covers and most of a line of type is the space between the letters. Measured
/// on every plate in the lane on 14 Dec: 4-28% for the text boards, 69% only for
/// the finish tiles, where the content is a numeral filling its tile.
///
/// Every number is printed for every plate on every screen, green or red,
/// because a percentage nobody reads is a check nobody has run.
Future<void> expectPlatesFilled(
  WidgetTester tester,
  Widget screen, {
  double emptyBandShare = 0.25,
  int tolerance = 12,
}) async {
  // The screen is pumped again inside the scan boundary: this check reads
  // pixels, and a check that reads the wrong tree measures nothing.
  await pumpForScan(tester, screen);
  final Finder plates = find.byType(MiniPlate);
  final int count = plates.evaluate().length;
  debugPrint('plate check: measuring $count plate(s)');
  expect(count, greaterThan(0), reason: 'the plate check found no plates to measure');

  final Finder scan = find.byKey(frameScanKey);
  expect(
    scan.evaluate().isNotEmpty,
    isTrue,
    reason:
        'the plate check reads pixels, so the screen has to be pumped inside the scan boundary '
        '(pumpForScan, or the band check that pumps it).',
  );
  final (Uint8List px, int width, int height) = await _capture(tester);
  final Size screenSize = tester.getSize(scan);
  final double scale = width / screenSize.width;
  debugPrint(
    'plate check: reading a ${width}x$height image of a '
    '${screenSize.width.toStringAsFixed(0)}x${screenSize.height.toStringAsFixed(0)} screen '
    '(scale ${scale.toStringAsFixed(2)})',
  );

  for (int i = 0; i < count; i++) {
    final Finder plate = plates.at(i);
    final Rect rect = tester.getRect(plate).shift(-tester.getTopLeft(scan));
    // Two pixels in from the edge: the plate's own border is not content.
    final int left = ((rect.left + 2) * scale).round().clamp(0, width - 1);
    final int right = ((rect.right - 2) * scale).round().clamp(left + 1, width);
    final int top = ((rect.top + 2) * scale).round().clamp(0, height - 1);
    final int bottom = ((rect.bottom - 2) * scale).round().clamp(top + 1, height);

    // The plate's background is whatever covers most of it. A gradient defeats a
    // single colour, so the tally is per colour and the winner is the mode.
    final Map<int, int> tally = <int, int>{};
    for (int y = top; y < bottom; y++) {
      for (int x = left; x < right; x++) {
        final int at = (y * width + x) * 4;
        final int key = (px[at] << 16) | (px[at + 1] << 8) | px[at + 2];
        tally[key] = (tally[key] ?? 0) + 1;
      }
    }
    int bg = 0;
    int bgCount = -1;
    tally.forEach((int colour, int n) {
      if (n > bgCount) {
        bgCount = n;
        bg = colour;
      }
    });
    final int br = (bg >> 16) & 0xFF;
    final int bgG = (bg >> 8) & 0xFF;
    final int bb = bg & 0xFF;

    int content = 0;
    int total = 0;
    int rowsWithContent = 0;
    int emptyRun = 0;
    int longestEmptyRun = 0;
    for (int y = top; y < bottom; y++) {
      bool rowHasContent = false;
      for (int x = left; x < right; x++) {
        final int at = (y * width + x) * 4;
        total++;
        if ((px[at] - br).abs() > tolerance ||
            (px[at + 1] - bgG).abs() > tolerance ||
            (px[at + 2] - bb).abs() > tolerance) {
          content++;
          rowHasContent = true;
        }
      }
      if (rowHasContent) {
        rowsWithContent++;
        emptyRun = 0;
      } else {
        emptyRun++;
        longestEmptyRun = emptyRun > longestEmptyRun ? emptyRun : longestEmptyRun;
      }
    }
    final double filled = total == 0 ? 0 : content / total;
    final int rows = bottom - top;
    final double rowShare = rows == 0 ? 0 : rowsWithContent / rows;
    final double emptyShare = rows == 0 ? 0 : longestEmptyRun / rows;
    debugPrint(
      'plate $i: ink ${(filled * 100).toStringAsFixed(0)}% of $total px, '
      'rows with content ${(rowShare * 100).toStringAsFixed(0)}% of $rows, '
      'longest empty band ${(emptyShare * 100).toStringAsFixed(0)}% '
      '($longestEmptyRun px, bg #${bg.toRadixString(16).padLeft(6, '0')})',
    );
    expect(
      total,
      greaterThan(0),
      reason: 'plate ${i + 1} of $count measured no pixels, so this check did not run',
    );
    expect(
      emptyShare,
      lessThanOrEqualTo(emptyBandShare),
      reason:
          'plate ${i + 1} of $count holds a band of ${(emptyShare * 100).toStringAsFixed(0)}% of its '
          'own height with nothing in it ($longestEmptyRun of $rows px). Its ink is only '
          '${(filled * 100).toStringAsFixed(0)}% and ${(rowShare * 100).toStringAsFixed(0)}% of its '
          'rows hold anything at all. A plate sizes to its content; a tall plate holding a line or '
          'two is an empty box with a border, and neither the band scan nor the fill check sees it.',
    );
  }
}
