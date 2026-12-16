/// The stale-paint sweep, one site per test.
///
/// The question for every widget here is not "does it look right" but "does it
/// paint again when the thing it shows changes". A widget that keeps the first
/// frame it ever drew is invisible to every golden in the repo, because the
/// golden is captured at one instant.
///
/// Method: paint state A, capture the boundary, change one input, pump ONE
/// frame with a fixed pump (never pumpAndSettle: a host's ambient ticker repeats
/// by design, so "no frames scheduled" never happens on a screen with a host on
/// it), capture again, and count the pixels that changed. Zero changed pixels on
/// a real state change is the defect; a number is the proof.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/widgets/character_sprite.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_backdrop.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_medal_row.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_explain_stage.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_intro.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_timer_ring.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import '../support/test_harness.dart';



const Key _shot = Key('sweep.shot');

Future<(Uint8List, int, int)> _capture(WidgetTester tester) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
  final ui.Image image = (await tester.runAsync(boundary.toImage))!;
  final ByteData? data = await tester.runAsync<ByteData?>(
    () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
  );
  final Uint8List pixels = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final int w = image.width, h = image.height;
  image.dispose();
  return (pixels, w, h);
}

int _changed(Uint8List a, Uint8List b) {
  int n = 0;
  for (int i = 0; i < a.length; i += 4) {
    if ((a[i] - b[i]).abs() > 8 || (a[i + 1] - b[i + 1]).abs() > 8 || (a[i + 2] - b[i + 2]).abs() > 8) {
      n++;
    }
  }
  return n;
}

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: const Color(0xFF1B1512),
    body: Center(
      child: RepaintBoundary(key: _shot, child: child),
    ),
  ),
);

/// A painter that never repaints, which is the defect this file is looking for.
///
/// Without it the sweep is a measurement that cannot fail: every site would come
/// back with a number and nothing would prove the number could have been zero.
class _FrozenPainter extends CustomPainter {
  _FrozenPainter(this.value);
  final double value;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * (value / 100), size.height),
      Paint()..color = const Color(0xFFB4791E),
    );
  }
  // The defect, deliberately: the value changes and the painter says nothing
  // needs repainting.
  @override
  bool shouldRepaint(_FrozenPainter oldDelegate) => false;
}

void main() {
  // The atlas decode never completes under the fake clock, so it happens once
  // before the first pump, as docs/render-harness.md says: otherwise the first
  // screen in the file that draws a character comes out empty.
  setUpAll(() async {
    await prepareTestApp();
    // The atlases have to be in the cache before the first pump, and preload is
    // real async so it runs here rather than under the fake clock. Without this
    // the sprite draws an empty box of the right size: 20,000 transparent pixels
    // that an RGB-only ink check reads as content.
    await CharacterAtlasCache.instance.preload(CharacterId.values);
  });

  testWidgets('quiz_explain_stage repaints when the beat moves', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Widget stage(double t) => QuizExplainStage(
      seconds: t,
      title: 'الشرح',
      accent: const Color(0xFFB4791E),
      sentence: 'الجواب الصح هو القاهرة.',
      sentenceIndex: 0,
    );

    await tester.pumpWidget(_host(stage(0.2)));
    await tester.pump();
    final (Uint8List a, int w, int h) = await _capture(tester);
    await tester.pumpWidget(_host(stage(3.6)));
    await tester.pump();
    final (Uint8List b, _, _) = await _capture(tester);

    final int n = _changed(a, b);
    debugPrint('quiz_explain_stage: beat 0.2s -> 3.6s changed $n of ${w * h} px '
        '(${(n / (w * h) * 100).toStringAsFixed(2)}%)');
    expect(n, greaterThan(0), reason: 'the stage kept its first frame when the beat moved');
  });

  testWidgets('character_sprite repaints when the beat changes', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final CharacterId id = CharacterId.values.firstWhere((CharacterId c) => c.hasAtlas,
        orElse: () => CharacterId.values.first);
    final CharacterBeat first = CharacterBeat.values.first;
    final CharacterBeat second = CharacterBeat.values.last;

    Widget sprite(CharacterBeat beat) => CharacterSprite(id: id, beat: beat, height: 200);

    await tester.pumpWidget(_host(sprite(first)));
    await tester.pump();
    final (Uint8List a, int w, int h) = await _capture(tester);
    await tester.pumpWidget(_host(sprite(second)));
    await tester.pump();
    final (Uint8List b, _, _) = await _capture(tester);

    final int n = _changed(a, b);
    // What the sprite DREW, before asking whether it redrew: a sprite with no
    // atlas paints an empty box of the right size, and a diff of that is 0.00%
    // for a reason that has nothing to do with stale paint.
    // Alpha first: a transparent pixel is not drawn content, and comparing only
    // RGB read a box of nothing as 20,000 px of ink.
    int ink = 0;
    for (int i = 0; i < a.length; i += 4) {
      if (a[i + 3] > 8) {
        ink++;
      }
    }
    debugPrint('character_sprite: drew $ink of ${w * h} px, then '
        '${first.name} -> ${second.name} changed $n (${(n / (w * h) * 100).toStringAsFixed(2)}%)');
    expect(ink, greaterThan(0), reason: 'the sprite drew nothing, so a 0.00% change measures nothing');
    expect(n, greaterThan(0), reason: 'the sprite kept its first cell when the beat changed');
  });

  testWidgets('millionaire_backdrop repaints when the room dims', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Widget room(double dim) => SizedBox(
      width: 400,
      height: 300,
      child: MillionaireBackdrop(dim: dim),
    );

    await tester.pumpWidget(_host(room(0)));
    await tester.pump(const Duration(milliseconds: 16));
    final (Uint8List a, int w, int h) = await _capture(tester);
    await tester.pumpWidget(_host(room(1)));
    await tester.pump(const Duration(milliseconds: 16));
    final (Uint8List b, _, _) = await _capture(tester);

    final int n = _changed(a, b);
    debugPrint('millionaire_backdrop: dim 0 -> 1 changed $n of ${w * h} px '
        '(${(n / (w * h) * 100).toStringAsFixed(2)}%)');
    expect(n, greaterThan(0), reason: 'the room did not dim');
  });

  testWidgets('millionaire_backdrop keeps moving under fixed pumps', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(const SizedBox(
      width: 400, height: 300, child: MillionaireBackdrop(dim: 0),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final (Uint8List a, int w, int h) = await _capture(tester);
    // The crowd breathes once every 3 s: 1.5 s is half a breath, and the lights
    // sweep on a 12 s cycle. Both are real motion, and both are driven by the
    // widget's own ticker rather than by a prop.
    for (int i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final (Uint8List b, _, _) = await _capture(tester);

    final int n = _changed(a, b);
    debugPrint('millionaire_backdrop: 1.44 s of its own motion changed $n of ${w * h} px '
        '(${(n / (w * h) * 100).toStringAsFixed(2)}%)');
    expect(n, greaterThan(0), reason: 'the backdrop ticked and painted nothing');
  });

  testWidgets('quiz_launch_intro repaints as its own clock runs', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(SizedBox(
      width: 400,
      height: 600,
      child: QuizLaunchIntro(picked: 3, rows: 4, onDone: () {}),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final (Uint8List a, int w, int h) = await _capture(tester);
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final (Uint8List b, _, _) = await _capture(tester);

    final int n = _changed(a, b);
    debugPrint('quiz_launch_intro: 0.96 s into its 3.0 s changed $n of ${w * h} px '
        '(${(n / (w * h) * 100).toStringAsFixed(2)}%)');
    expect(n, greaterThan(0), reason: 'the intro ran its clock and painted one frame');
  });

  testWidgets('the sweep can fail: a painter that refuses to repaint measures zero', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Widget bar(double v) => CustomPaint(size: const Size(300, 60), painter: _FrozenPainter(v));
    await tester.pumpWidget(_host(bar(20)));
    await tester.pump();
    final (Uint8List a, int w, int h) = await _capture(tester);
    await tester.pumpWidget(_host(bar(90)));
    await tester.pump();
    final (Uint8List b, _, _) = await _capture(tester);

    final int n = _changed(a, b);
    debugPrint('negative control: a frozen painter changed $n of ${w * h} px');
    expect(n, 0, reason: 'the control was supposed to stay frozen; if it moved, the probe is measuring something else');
  });

  testWidgets('quiz_timer_ring repaints when the seconds change', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(QuizTimerRing(
      seconds: 60, total: 60, running: true, onToggle: () {}, onRestart: () {},
    )));
    await tester.pump();
    final (Uint8List a, int w, int h) = await _capture(tester);

    await tester.pumpWidget(_host(QuizTimerRing(
      seconds: 30, total: 60, running: true, onToggle: () {}, onRestart: () {},
    )));
    await tester.pump();
    final (Uint8List b, _, _) = await _capture(tester);

    final int n = _changed(a, b);
    debugPrint('quiz_timer_ring: 60s -> 30s changed $n of ${w * h} px '
        '(${(n / (w * h) * 100).toStringAsFixed(2)}%)');
    expect(n, greaterThan(0), reason: 'the ring kept its first frame when the seconds halved');
  });

  testWidgets('millionaire_medal_row repaints when a medal is spent', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Set<MillionaireLifeline> used = <MillionaireLifeline>{};
    Widget row() => MillionaireMedalRow(
      lifelines: MillionaireLifeline.values,
      isUsed: used.contains,
      onUse: (MillionaireLifeline _) {},
    );

    await tester.pumpWidget(_host(row()));
    await tester.pump();
    final (Uint8List a, int w, int h) = await _capture(tester);

    used.add(MillionaireLifeline.fiftyFifty);
    await tester.pumpWidget(_host(row()));
    await tester.pump();
    final (Uint8List b, _, _) = await _capture(tester);

    final int n = _changed(a, b);
    debugPrint('millionaire_medal_row: one medal spent changed $n of ${w * h} px '
        '(${(n / (w * h) * 100).toStringAsFixed(2)}%)');
    expect(n, greaterThan(0), reason: 'the strike did not appear on the spent medal');
  });
}
