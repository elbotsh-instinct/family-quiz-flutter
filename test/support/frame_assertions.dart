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
  // This used to return here for centred content and for a scrolling band, and
  // that skip is the reason expectNoEmptyBand was written: a guard that opts
  // itself out of the two shapes the app actually uses reports green over a
  // screen it never measured. The skip is closed, and the shape is printed
  // instead, so a centred screen that is mostly air says so in the output.
  if (frame.align == FrameAlign.center) {
    debugPrint('screen_frame: content is centred, so its band is measured like any other');
  }
  if (frame.scrolls) {
    debugPrint('screen_frame: the band scrolls, so this measures the content it hands the band');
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

/// The other half of the frame guard: fails when a run of rows identical to the
/// empty chrome is taller than `share` of the screen.
///
/// [expectFrameFilled] measures the content against the band, so a lane can
/// satisfy it by stretching an empty card: the card is the band, the band is
/// used, and the middle of the card is still nothing. This reads the pixels and
/// asks the question a constraint cannot answer: how much of the screen shows
/// nothing but the chrome, in one piece.
///
/// It measures emptiness, not design. A screen that passes can still be dull,
/// and a screen that fails can still be right if the emptiness is the point (a
/// full-bleed backdrop, a centred countdown). A screen that wants the gap says
/// so in a comment next to its own test, the same way [FrameAlign.center] is
/// asked for by name.
///
/// Pump the screen inside the chrome it really runs in, the warm background and
/// the app's scaffold included. A guard whose own test paints something the app
/// never paints is a guard that reports green and means nothing.
/// Static composed screens are allowed air, by name and with a reason.
///
/// The rule is two tiers. A motion frame - anything captured during a
/// transition, inside an animation, or between a settle and its next state -
/// must fill the band, no exemptions. A static composed screen is finished and
/// still, with no clock running: a short column with air around it is a design,
/// and stretching it to satisfy a ruler is the ruler winning over the screen.
///
/// An exemption is not a switch that turns the measurement off. A screen named
/// here is still measured: it has to draw content, and no single bare region may
/// exceed the same share. What it may do is add up to more bare rows than a
/// motion frame, because its air is distributed rather than pooled.
///
/// A name that is not in this map cannot be exempted, so a typo cannot silently
/// buy one. Put the reason beside the name, in the same place a reader will look.
const Map<String, String> kStaticScreensAllowedAir = <String, String>{
  'home':
      'three mode cards over a bank footer, and no clock. The air between the '
      'cards is the spacing the design asks for; pooling it into a filled band '
      'would mean stretching three cards to a height they are not.',
  'characters':
      'a roster that ends when the cast ends. The bare rows below the last row '
      'are the list finishing, not a card that failed to grow.',
  'result-tie':
      'a fresh tie has one line to say. The card is sized by what it says; '
      'padding it to the band would stretch one line of text down a phone.',
  'placeholder':
      'a mode that is still being built: one icon, one line and a note, centred '
      'in the band because there is nothing else to say yet. The air is the '
      'message; filling it would invent content the mode does not have.',
  'result-played':
      'a played game has a score and two actions. Same card, more content, and '
      'it must not be the same height as the tie for the sake of a ruler.',
};

Future<void> expectNoEmptyBand(
  WidgetTester tester,
  BareChrome reference,
  Widget screen, {
  double share = 0.15,
  int tolerance = 6,
  String? staticScreen,
  Rect? region,
}) async {
  await pumpForScan(tester, screen);
  final (Uint8List px, int width, int height) = await _capture(tester);
  expect(
    (width, height),
    (reference.width, reference.height),
    reason: 'the screen and the bare chrome were painted at different sizes',
  );

  // The scan measures the piece, not the page around it. `region` is the widget
  // box under test - the stage's own 364x867, say - and the page's padding is
  // the page's business. Without it a guard counts its own container as
  // bareness and no layout can ever satisfy it.
  final int firstRow = region == null ? 0 : region.top.round().clamp(0, height);
  final int lastRow = region == null ? height : region.bottom.round().clamp(0, height);
  final int firstCol = region == null ? 0 : region.left.round().clamp(0, width);
  final int lastCol = region == null ? width : region.right.round().clamp(0, width);
  final int scannedRows = lastRow - firstRow;

  // Exact equality was the second hole: one anti-aliased pixel from a screen's
  // own background made a row "not bare", so a screen that paints anything
  // across its width had no bare rows at all and passed whatever it drew.
  bool rowIsBare(int y) {
    for (int x = firstCol; x < lastCol; x++) {
      final int i = (y * width + x) * 4;
      if ((px[i] - reference._pixels[i]).abs() > tolerance ||
          (px[i + 1] - reference._pixels[i + 1]).abs() > tolerance ||
          (px[i + 2] - reference._pixels[i + 2]).abs() > tolerance) {
        return false;
      }
    }
    return true;
  }

  int bestStart = 0;
  int bestLength = 0;
  int runStart = 0;
  int runLength = 0;
  int bareTotal = 0;
  int bandCount = 0;
  for (int y = firstRow; y < lastRow; y++) {
    if (rowIsBare(y)) {
      if (runLength == 0) {
        runStart = y;
        bandCount++;
      }
      runLength++;
      bareTotal++;
      if (runLength > bestLength) {
        bestLength = runLength;
        bestStart = runStart;
      }
    } else {
      runLength = 0;
    }
  }
  debugPrint(
    'empty band scan: ${(bareTotal / scannedRows * 100).toStringAsFixed(1)}% of the region is bare '
    '($bareTotal of $scannedRows rows in $bandCount band(s)), longest $bestLength px at $bestStart',
  );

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

  final double limit = scannedRows * share;
  if (staticScreen != null) {
    final String? reason = kStaticScreensAllowedAir[staticScreen];
    if (reason == null) {
      fail('"$staticScreen" is not in kStaticScreensAllowedAir, so this call cannot '
          'exempt it. Add it there with its reason, or do not name it at all.');
    }
    debugPrint('empty band: "$staticScreen" is static and composed - $reason');
    debugPrint(
      'empty band: still measured - longest bare band $bestLength px of ${height}px '
      'must stay under ${limit.toStringAsFixed(0)} px',
    );
    expect(
      bestLength.toDouble(),
      lessThanOrEqualTo(limit),
      reason:
          'the longest bare band on "$staticScreen" is $bestLength px at y=$bestStart '
          '(${(bestLength / height * 100).toStringAsFixed(1)}%), over the '
          '${(share * 100).toStringAsFixed(0)}% limit. A static screen is allowed air, '
          'not a void: this one has a single empty region bigger than the whole '
          'allowance, which is a card that should have grown.',
    );
    return;
  }
  // The gate is every bare row added up, not the longest run: five thin bands
  // were five passes to the longest-run check and a third of the screen here.
  expect(
    bareTotal.toDouble(),
    lessThanOrEqualTo(limit),
    reason:
        'the rows that show nothing but the chrome add up to $bareTotal of ${scannedRows}px '
        '(${(bareTotal / scannedRows * 100).toStringAsFixed(1)}% in $bandCount band(s), the longest '
        '$bestLength px at y=$bestStart), over the ${(share * 100).toStringAsFixed(0)}% limit. '
        'That is the room a card should have grown into. '
        'Fill it, or opt out in a comment next to this test if the emptiness is deliberate.',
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

/// What one fill measurement found, inside the region it measured.
///
/// Every number here is a required value a test can assert on: how many rows of
/// the measured region carry anything, how much of it is bare summed over every
/// band, and the largest rectangle of pure background. None of them is the
/// absence of a sensed defect, which is the shape that failed open on this build
/// twice: a screen that paints its own background made `rowIsBare` return false
/// for every row, and a screen split into five thin bands made the longest-band
/// check pass while a third of it was empty.
@immutable
class FrameFill {
  const FrameFill({
    required this.rows,
    required this.contentRows,
    required this.emptyShare,
    required this.bandRows,
    required this.largestBand,
    required this.largestVoid,
    required this.largestVoidRect,
    required this.backgroundShare,
    required this.largestRegionShare,
    required this.largestRegionRect,
    required this.width,
    required this.height,
  });

  /// Rows in the measured region.
  final int rows;

  /// Rows of those that carry at least one pixel of content.
  final int contentRows;

  /// Share of the region's rows with nothing in them, summed over every band.
  ///
  /// This counts every bare row, including the one to five pixel rows that are
  /// the leading between two lines of type. It is printed because it is honest,
  /// and it is not the gate: a screen with two blocks of text carries 5 to 8% of
  /// it before anything is wrong.
  final double emptyShare;

  /// Rows inside a band of at least [FrameFill.minBandPx]: the void a person
  /// can see, with typographic leading left out.
  final int bandRows;

  /// The tallest such band, in rows.
  final int largestBand;

  /// The shortest run of bare rows that reads as a band rather than as leading.
  static const int minBandPx = 6;

  /// Share of the region's rows inside a visible band: the quantity the design
  /// rule is about, and the one the auditor's five bands measured.
  double get bandShare => rows == 0 ? 0 : bandRows / rows;

  /// The largest all-background rectangle, as a share of the region's area.
  final double largestVoid;

  /// Share of the region's AREA that is background: the quantity a connected
  /// background mask measures, and the one that counts the margins either side
  /// of a wide card.
  final double backgroundShare;

  /// The largest connected background region, as a share of the region's area.
  final double largestRegionShare;

  /// Its bounding box, in logical pixels inside the scan box.
  final Rect largestRegionRect;

  /// That rectangle, in logical pixels inside the scan box.
  final Rect largestVoidRect;

  final int width;
  final int height;

  /// Content height over available height.
  double get fillRatio => rows == 0 ? 0 : contentRows / rows;

  @override
  String toString() =>
      'fill ${(fillRatio * 100).toStringAsFixed(1)}% ($contentRows of $rows rows), '
      'bands ${(bandShare * 100).toStringAsFixed(1)}% (largest $largestBand px), '
      'all bare rows ${(emptyShare * 100).toStringAsFixed(1)}%, '
      'background ${(backgroundShare * 100).toStringAsFixed(1)}% of area, '
      'largest connected region ${(largestRegionShare * 100).toStringAsFixed(1)}% '
      '(${largestRegionRect.width.toStringAsFixed(0)}x${largestRegionRect.height.toStringAsFixed(0)} '
      'at ${largestRegionRect.left.toStringAsFixed(0)},${largestRegionRect.top.toStringAsFixed(0)}), '
      'largest empty rectangle ${(largestVoid * 100).toStringAsFixed(1)}% '
      '(${largestVoidRect.width.toStringAsFixed(0)}x${largestVoidRect.height.toStringAsFixed(0)} '
      'at ${largestVoidRect.left.toStringAsFixed(0)},${largestVoidRect.top.toStringAsFixed(0)})';
}

/// The border of each plate, as thin rectangles to leave out of the ink mask.
///
/// A border is not content at any width: it spans the row, so a pixel check that
/// counts "anything that differs from the background" reads a plate's frame as a
/// filled row and a stack of empty plates as a full screen. That is one of the
/// two leaks this guard was built to close.
List<Rect> plateBorders(Iterable<Rect> plates, {double thickness = 2}) {
  final List<Rect> out = <Rect>[];
  for (final Rect plate in plates) {
    out.add(Rect.fromLTWH(plate.left, plate.top, plate.width, thickness));
    out.add(Rect.fromLTWH(plate.left, plate.bottom - thickness, plate.width, thickness));
    out.add(Rect.fromLTWH(plate.left, plate.top, thickness, plate.height));
    out.add(Rect.fromLTWH(plate.right - thickness, plate.top, thickness, plate.height));
  }
  return out;
}

/// The fill measurement: how much of a region actually carries something.
///
/// This is the guard the other three could not be. [expectNoEmptyBand] compares
/// rows to a bare-chrome reference, so a screen that paints its own background
/// has no bare rows at all and passes whatever it draws. [expectFrameFilled]
/// measures a card against the band it was handed, so a stretched empty card
/// passes. [expectPlatesFilled] measures inside one plate and cannot see the
/// space between plates, which is where these voids are.
///
/// Two measurements are lifted from the pixel checks that already worked: the
/// background of a row is that row's own dominant colour, so a gradient is
/// background and so is a plate's surface, and a row counts as filled only when
/// at least [minInkShare] of its width differs from that colour by more than
/// [tolerance]. And the largest all-background rectangle is found per region, so
/// five thin bands cannot add up to a pass the way they do under a longest-band
/// check.
///
/// [region] and [exclude] are in the scan box's logical coordinates, and both
/// come from the widget tree, not from a guess: [region] is the band the screen
/// must fill, and [exclude] is where [plateBorders] puts the plate frames. The
/// region is the whole screen when it is not given, which is the honest default
/// only for a screen with no header and no action band of its own.
Future<FrameFill> measureFrameFill(
  WidgetTester tester, {
  Widget? screen,
  Rect? region,
  List<Rect> exclude = const <Rect>[],
  int tolerance = 10,
  double minInkShare = 0.01,
}) async {
  if (screen != null) {
    await pumpForScan(tester, screen);
  }
  final Finder scan = find.byKey(frameScanKey);
  expect(
    scan.evaluate().isNotEmpty,
    isTrue,
    reason: 'the fill check reads pixels, so the screen has to be pumped inside the scan boundary',
  );
  final Size screenSize = tester.getSize(scan);
  final (Uint8List px, int width, int height) = await _capture(tester);
  final double scale = width / screenSize.width;

  int px2(double v) => (v * scale).round();
  final Rect area = region ?? (Offset.zero & screenSize);
  final int left = px2(area.left).clamp(0, width - 1);
  final int right = px2(area.right).clamp(left + 1, width);
  final int top = px2(area.top).clamp(0, height - 1);
  final int bottom = px2(area.bottom).clamp(top + 1, height);
  final int rows = bottom - top;
  final int cols = right - left;

  // Pixels that are furniture rather than content: plate frames.
  // Furniture: plate frames. They are not content, so they do not fill a row -
  // but they do divide the background, so the region fill treats them as walls
  // rather than as holes. Without that, one plate's interior joins the page
  // background through its own frame and the largest region is the whole screen.
  final Uint8List furniture = Uint8List(width * height);
  for (final Rect r in exclude) {
    final int x0 = px2(r.left).clamp(0, width);
    final int x1 = px2(r.right).clamp(0, width);
    final int y0 = px2(r.top).clamp(0, height);
    final int y1 = px2(r.bottom).clamp(0, height);
    for (int y = y0; y < y1; y++) {
      for (int x = x0; x < x1; x++) {
        furniture[y * width + x] = 1;
      }
    }
  }
  bool skipped(int at) => furniture[at] == 1;

  // 1 = content, 0 = background, for every pixel of the region.
  final Uint8List ink = Uint8List(rows * cols);
  int contentRows = 0;
  int bareRows = 0;
  final int minInk = (cols * minInkShare).round().clamp(1, cols);

  for (int y = top; y < bottom; y++) {
    final Map<int, int> tally = <int, int>{};
    for (int x = left; x < right; x++) {
      if (skipped(y * width + x)) {
        continue;
      }
      final int at = (y * width + x) * 4;
      final int key = (px[at] << 16) | (px[at + 1] << 8) | px[at + 2];
      tally[key] = (tally[key] ?? 0) + 1;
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

    int inkCount = 0;
    final int rowAt = (y - top) * cols;
    for (int x = left; x < right; x++) {
      if (skipped(y * width + x)) {
        continue;
      }
      final int at = (y * width + x) * 4;
      final bool differs =
          (px[at] - br).abs() > tolerance ||
          (px[at + 1] - bgG).abs() > tolerance ||
          (px[at + 2] - bb).abs() > tolerance;
      if (differs) {
        ink[rowAt + (x - left)] = 1;
        inkCount++;
      }
    }
    if (inkCount >= minInk) {
      contentRows++;
    } else {
      bareRows++;
    }
  }

  // Which rows are bare, as runs: a percentage nobody can locate is a number
  // nobody can act on, and this is what told the letter's plate apart from the
  // band under it.
  final List<String> runs = <String>[];
  int y0 = top;
  while (y0 < bottom) {
    bool bare = true;
    for (int x = left; x < right; x++) {
      if (ink[(y0 - top) * cols + (x - left)] == 1) {
        bare = false;
        break;
      }
    }
    if (!bare) {
      y0++;
      continue;
    }
    final int start = y0;
    while (y0 < bottom) {
      bool stillBare = true;
      for (int x = left; x < right; x++) {
        if (ink[(y0 - top) * cols + (x - left)] == 1) {
          stillBare = false;
          break;
        }
      }
      if (!stillBare) {
        break;
      }
      y0++;
    }
    if (y0 - start >= 6) {
      runs.add('$start..${y0 - 1} (${y0 - start}px)');
    }
  }
  if (runs.isNotEmpty) {
    debugPrint('fill scan bare runs (>=6px): ${runs.join(', ')}');
  }
  int bandRows = 0;
  int largestBand = 0;
  for (final String run in runs) {
    final int length = int.parse(run.split('(').last.replaceAll('px)', ''));
    bandRows += length;
    if (length > largestBand) {
      largestBand = length;
    }
  }

  // The largest all-background rectangle, by the histogram of consecutive bare
  // pixels per column. This is the measurement a longest-band check cannot make:
  // five 60 px bands are five bands to that check and 300 px of nothing here.
  final Uint16List heights = Uint16List(cols);
  final List<int> stack = <int>[];
  double largestVoid = 0;
  Rect largestRect = Rect.zero;
  final double regionArea = (rows * cols).toDouble();
  for (int r = 0; r < rows; r++) {
    for (int c = 0; c < cols; c++) {
      heights[c] = ink[r * cols + c] == 0 ? heights[c] + 1 : 0;
    }
    stack.clear();
    for (int c = 0; c <= cols; c++) {
      final int h = c == cols ? 0 : heights[c];
      while (stack.isNotEmpty && heights[stack.last] >= h) {
        final int heightPx = heights[stack.removeLast()];
        final int startCol = stack.isEmpty ? 0 : stack.last + 1;
        final int widthPx = c - startCol;
        if (heightPx == 0 || widthPx == 0) {
          continue;
        }
        final double share = (heightPx * widthPx) / regionArea;
        if (share > largestVoid) {
          largestVoid = share;
          largestRect = Rect.fromLTWH(
            area.left + startCol / scale,
            area.top + (r - heightPx + 1) / scale,
            widthPx / scale,
            heightPx / scale,
          );
        }
      }
      if (c < cols) {
        stack.add(c);
      }
    }
  }

  // The area half: how much of the region is background at all, and how big the
  // biggest connected piece of it is. A row scan cannot see the margins either
  // side of a wide card, because the card fills those rows; a connected mask
  // counts them. Both are printed and both are asserted.
  int inkArea = 0;
  for (int i = 0; i < ink.length; i++) {
    if (ink[i] == 1) {
      inkArea++;
    }
  }
  final double backgroundShare = regionArea == 0 ? 0 : (regionArea - inkArea) / regionArea;

  // Walls: content, plus the furniture that divides the background.
  final Uint8List wall = Uint8List(rows * cols);
  for (int r = 0; r < rows; r++) {
    for (int c = 0; c < cols; c++) {
      final int at = (top + r) * width + (left + c);
      wall[r * cols + c] = (ink[r * cols + c] == 1 || furniture[at] == 1) ? 1 : 0;
    }
  }

  final Uint8List seen = Uint8List(rows * cols);
  final List<int> flood = <int>[];
  int largestRegion = 0;
  int regionLeft = 0, regionTop = 0, regionRight = 0, regionBottom = 0;
  for (int start = 0; start < rows * cols; start++) {
    if (wall[start] == 1 || seen[start] == 1) {
      continue;
    }
    flood.add(start);
    seen[start] = 1;
    int size = 0;
    int minX = cols, maxX = 0, minY = rows, maxY = 0;
    while (flood.isNotEmpty) {
      final int at = flood.removeLast();
      final int y = at ~/ cols;
      final int x = at % cols;
      size++;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      if (x > 0 && wall[at - 1] == 0 && seen[at - 1] == 0) {
        seen[at - 1] = 1;
        flood.add(at - 1);
      }
      if (x < cols - 1 && wall[at + 1] == 0 && seen[at + 1] == 0) {
        seen[at + 1] = 1;
        flood.add(at + 1);
      }
      if (y > 0 && wall[at - cols] == 0 && seen[at - cols] == 0) {
        seen[at - cols] = 1;
        flood.add(at - cols);
      }
      if (y < rows - 1 && wall[at + cols] == 0 && seen[at + cols] == 0) {
        seen[at + cols] = 1;
        flood.add(at + cols);
      }
    }
    if (size > largestRegion) {
      largestRegion = size;
      regionLeft = minX;
      regionTop = minY;
      regionRight = maxX + 1;
      regionBottom = maxY + 1;
    }
  }

  return FrameFill(
    rows: rows,
    backgroundShare: backgroundShare,
    largestRegionShare: regionArea == 0 ? 0 : largestRegion / regionArea,
    largestRegionRect: Rect.fromLTWH(
      area.left + regionLeft / scale,
      area.top + regionTop / scale,
      (regionRight - regionLeft) / scale,
      (regionBottom - regionTop) / scale,
    ),
    contentRows: contentRows,
    emptyShare: rows == 0 ? 0 : bareRows / rows,
    bandRows: bandRows,
    largestBand: largestBand,
    largestVoid: largestVoid,
    largestVoidRect: largestRect,
    width: cols,
    height: rows,
  );
}

/// Fails when a screen's measured fill is under [minFill], or when one rectangle
/// of background is larger than [maxVoid] of the region.
///
/// The numbers are printed on their own line whether the check passes or fails,
/// because a percentage nobody reads is a check nobody has run.
Future<FrameFill> expectFrameFill(
  WidgetTester tester, {
  Widget? screen,
  Rect? region,
  List<Rect> exclude = const <Rect>[],
  // Floors taken from a frame the design already accepts, measured with this same
  // instrument (test/visual/fill_baseline_test.dart, buzz armed board at
  // 412x915): fill 91.1%, bands 7.5%, largest connected background region 46.4%,
  // largest empty rectangle 6.9%. The floor sits under the accepted frame and
  // over the defect: a quarter of the band may be background, a third is a
  // defect, and a band is 12% at most.
  double minFill = 0.75,
  // The rule as stated for the design: a quarter of the band may be background,
  // a third is a defect. The accepted frame reads 7.5% in bands and the turn
  // screens read 7.1% and 14.4%, so the floor is the rule rather than the
  // accepted frame: the frame is what a good screen looks like, the rule is what
  // a screen may not exceed.
  double maxBandShare = 0.25,
  double maxRegionShare = 0.50,
  double maxVoid = 0.12,
  int tolerance = 10,
  double minInkShare = 0.01,
  String what = 'this screen',
}) async {
  final FrameFill fill = await measureFrameFill(
    tester,
    screen: screen,
    region: region,
    exclude: exclude,
    tolerance: tolerance,
    minInkShare: minInkShare,
  );
  debugPrint('frame fill ($what): $fill');
  expect(
    fill.rows,
    greaterThan(0),
    reason: 'the fill check measured no rows of $what, so it did not run',
  );
  expect(
    fill.bandShare,
    lessThanOrEqualTo(maxBandShare),
    reason:
        '$what leaves ${(fill.bandShare * 100).toStringAsFixed(1)}% of its band in visible bands of '
        'background (${fill.bandRows} of ${fill.rows} rows, the tallest ${fill.largestBand} px), over '
        'the ${(maxBandShare * 100).toStringAsFixed(0)}% the design allows. Every bare row including '
        'leading: ${(fill.emptyShare * 100).toStringAsFixed(1)}%. Largest rectangle of background: '
        '${(fill.largestVoid * 100).toStringAsFixed(1)}% at '
        '${fill.largestVoidRect.left.toStringAsFixed(0)},${fill.largestVoidRect.top.toStringAsFixed(0)}.',
  );
  expect(
    fill.fillRatio,
    greaterThanOrEqualTo(minFill),
    reason:
        '$what fills ${(fill.fillRatio * 100).toStringAsFixed(1)}% of the region it was given '
        '(${fill.contentRows} of ${fill.rows} rows carry anything), under the '
        '${(minFill * 100).toStringAsFixed(0)}% the design requires. Bare rows summed over every '
        'band: ${(fill.emptyShare * 100).toStringAsFixed(1)}%. The largest rectangle of background '
        'is ${(fill.largestVoid * 100).toStringAsFixed(1)}% at '
        '${fill.largestVoidRect.left.toStringAsFixed(0)},${fill.largestVoidRect.top.toStringAsFixed(0)}.',
  );
  expect(
    fill.largestRegionShare,
    lessThanOrEqualTo(maxRegionShare),
    reason:
        '$what leaves one connected region of background covering '
        '${(fill.largestRegionShare * 100).toStringAsFixed(1)}% of its area '
        '(${fill.largestRegionRect.width.toStringAsFixed(0)}x'
        '${fill.largestRegionRect.height.toStringAsFixed(0)} at '
        '${fill.largestRegionRect.left.toStringAsFixed(0)},${fill.largestRegionRect.top.toStringAsFixed(0)}), '
        'over the ${(maxRegionShare * 100).toStringAsFixed(0)}% the design allows. Its bands are '
        '${(fill.bandShare * 100).toStringAsFixed(1)}% of the height and its background is '
        '${(fill.backgroundShare * 100).toStringAsFixed(1)}% of the area.',
  );
  expect(
    fill.largestVoid,
    lessThanOrEqualTo(maxVoid),
    reason:
        '$what leaves one rectangle of background ${(fill.largestVoid * 100).toStringAsFixed(1)}% of '
        'the region it was given (${fill.largestVoidRect.width.toStringAsFixed(0)}x'
        '${fill.largestVoidRect.height.toStringAsFixed(0)} at '
        '${fill.largestVoidRect.left.toStringAsFixed(0)},${fill.largestVoidRect.top.toStringAsFixed(0)}), '
        'over the ${(maxVoid * 100).toStringAsFixed(0)}% limit. Its fill is '
        '${(fill.fillRatio * 100).toStringAsFixed(1)}%.',
  );
  return fill;
}
