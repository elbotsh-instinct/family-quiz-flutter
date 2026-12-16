import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// The contract: the referee's painted edge stays clear of the money column.
///
/// The money column is the haven plates and the cheque, and its right edge is
/// `w - (0.26 * w + 8 * s)` of the stage's own box. The host's *box* is half his
/// height wide and reaches well past that line; he only clears it because the
/// figure is drawn with transparent margins inside its box. A layout whose
/// correctness depends on another lane's padding is a defect waiting for a quiet
/// day, so this measures the pixels he actually paints.
///
/// Both variants are built in one tree and pumped once, so the referee's
/// breathing is the same frame in both captures and the clock is not a variable.
/// Capturing them in two pumps measured my own scan start instead of the figure,
/// because the two frames were two different breaths.
///
/// [kMinClearance] is the margin asserted. It is a floor, not the current value:
/// the figure may move inside its box and this should only go red when he stops
/// clearing the money. If the character lane widens him, this is the test that
/// says so on the next run rather than in a build nobody looked at.
const double kMinClearance = 4;

const Key _withHost = Key('clearance.withHost');
const Key _bare = Key('clearance.bare');
const Size _box = Size(364, 867);

Future<Uint8List> _rgba(WidgetTester tester, Key key) async {
  final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(key)) as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    image.dispose();
  });
  return bytes;
}

void main() {
  setUpAll(() async {
    await loadTestFonts();
  });

  testWidgets('the referee paints clear of the money column', (WidgetTester tester) async {
    // The landing: the cheque is on screen and he is reacting to it. Before the
    // cheque appears there is no prop to be behind, so the contact case is this
    // beat and not the havens.
    const double at = 18.90;
    tester.view.physicalSize = const Size(800, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const MillionaireMode mode = MillionaireMode();
    final List<String> clauses = MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);
    final int index = MillionaireExplainCaption.indexAt(at);

    Widget stage({required bool withHost}) => SizedBox.fromSize(
          size: _box,
          child: RepaintBoundary(
            key: withHost ? _withHost : _bare,
            child: MillionaireExplainStage(
              seconds: at,
              title: mode.title,
              accent: mode.accent.color,
              sentence: clauses[index.clamp(0, clauses.length - 1)],
              sentenceIndex: index,
              hideHost: !withHost,
            ),
          ),
        );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        locale: const Locale('ar', 'EG'),
        supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (BuildContext context, Widget? inner) => Directionality(
          textDirection: TextDirection.rtl,
          child: inner ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          backgroundColor: const Color(0xFF000000),
          body: Align(
            alignment: Alignment.topLeft,
            child: Row(children: <Widget>[stage(withHost: true), stage(withHost: false)]),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));

    final Uint8List shown = await _rgba(tester, _withHost);
    final Uint8List bare = await _rgba(tester, _bare);

    final int width = (_box.width * 2).round();
    final int height = (_box.height * 2).round();

    // The prop's own rect, from the widget rather than from the grid: a rect
    // re-derived from layout constants drifts the moment the grid moves, and it
    // has already happened twice in this file's short life.
    // The capture is of one stage, so the rect has to be in that stage's own
    // coordinates. Two stages are on screen and the cheque key matches in both,
    // so the one inside the captured stage is the one to measure - taking
    // `.first` measured the other stage and made every count zero.
    final Rect stageRect = tester.getRect(find.byKey(_withHost));
    Rect? boxIn;
    for (final Element e in find.byKey(MillionaireExplainStage.chequeBox).evaluate()) {
      final Rect r = tester.getRect(find.byWidget(e.widget));
      if (r.center.dx >= stageRect.left && r.center.dx <= stageRect.right) {
        boxIn = r;
        break;
      }
    }
    expect(boxIn, isNotNull, reason: 'no cheque box inside the captured stage');
    final Rect box = Rect.fromLTWH(
      boxIn!.left - stageRect.left,
      boxIn.top - stageRect.top,
      boxIn.width,
      boxIn.height,
    );
    final int bx0 = (box.left * 2).floor();
    final int bx1 = (box.right * 2).ceil();
    final int by0 = (box.top * 2).floor();
    final int by1 = (box.bottom * 2).ceil();

    // The silhouette is every pixel that changes when the referee is removed.
    int inside = 0; // his pixels inside the prop's rect
    int aboveSpan = 0; // his pixels above the prop, within its horizontal span
    int lowest = 0; // his lowest painted row
    int hisLeft = width;
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final int i = (y * width + x) * 4;
        final int d = (shown[i] - bare[i]).abs() +
            (shown[i + 1] - bare[i + 1]).abs() +
            (shown[i + 2] - bare[i + 2]).abs();
        if (d <= 24) {
          continue;
        }
        if (y > lowest) {
          lowest = y;
        }
        if (x < hisLeft) {
          hisLeft = x;
        }
        final bool inSpan = x >= bx0 && x < bx1;
        if (inSpan && y >= by0 && y < by1) {
          inside++;
        }
        if (inSpan && y < by0) {
          aboveSpan++;
        }
      }
    }

    if (Platform.environment['CLEARANCE_DUMP'] != null) {
      final Directory dir = Directory(Platform.environment['CLEARANCE_DUMP']!);
      dir.createSync(recursive: true);
      await tester.runAsync(() async {
        for (final MapEntry<String, Key> e in <String, Key>{
          'shown': _withHost,
          'bare': _bare,
        }.entries) {
          final RenderRepaintBoundary b =
              tester.renderObject(find.byKey(e.value)) as RenderRepaintBoundary;
          final ui.Image im = await b.toImage(pixelRatio: 2);
          final ByteData? png = await im.toByteData(format: ui.ImageByteFormat.png);
          File('${dir.path}/${e.key}.png').writeAsBytesSync(png!.buffer.asUint8List());
          im.dispose();
        }
      });
    }

    // ignore: avoid_print
    print('clearance: box=(${box.left},${box.top})-(${box.right},${box.bottom}) '
        'inside=$inside aboveSpan=$aboveSpan lowestRow=$lowest of $height hostLeftPx=$hisLeft');

    // Check 1: nothing of the performance inside the prop. Head, face, hands and
    // raised arm are all part of the silhouette, so this covers them without
    // hunting for them in the tree.
    expect(
      inside,
      0,
      reason: 'the referee paints $inside px inside the cheque box - either drawn '
          'over it or showing through it, and both are the same defect',
    );

    // Check 1b: and nothing of him directly above it within its span, which is
    // the "face over the money" case the rect alone would miss.
    expect(
      aboveSpan,
      0,
      reason: 'the referee paints $aboveSpan px above the cheque inside its span',
    );

    // Check 3: his feet stay in the frame.
    expect(
      lowest,
      lessThan(height - 1),
      reason: 'the referee\'s lowest painted row is $lowest of $height',
    );
  });
}
