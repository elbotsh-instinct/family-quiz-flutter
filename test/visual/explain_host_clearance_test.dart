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
    // The beat the haven plates are lit and he is at his widest.
    const double at = 13.20;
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

    // The column's right edge in the stage's own logical pixels, doubled.
    const double s = 1;
    final double columnEdge = _box.width - (0.26 * _box.width + 8 * s);

    // The host is the only difference between the two captures.
    int hostEdge = width;
    for (int x = 0; x < width; x++) {
      int differing = 0;
      for (int y = 0; y < height; y++) {
        final int i = (y * width + x) * 4;
        final int d = (shown[i] - bare[i]).abs() +
            (shown[i + 1] - bare[i + 1]).abs() +
            (shown[i + 2] - bare[i + 2]).abs();
        if (d > 24) {
          differing++;
        }
      }
      if (differing > 40) {
        hostEdge = x;
        break;
      }
    }

    final double edge = hostEdge / 2;
    // ignore: avoid_print
    print('clearance: column edge $columnEdge, host paints from $edge, clearance ${edge - columnEdge}');
    expect(
      edge - columnEdge,
      greaterThanOrEqualTo(kMinClearance),
      reason: 'the referee paints within $kMinClearance logical px of the money column',
    );
  });
}
