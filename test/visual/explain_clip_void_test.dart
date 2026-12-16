import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_explain_stage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

const Key _shot = Key('tmp.clip.shot');
const Size _box = Size(364, 867);

double _largestShare(Uint8List px, int w, int h) {
  final int n = w * h;
  final Float64List g = Float64List(n);
  for (int i = 0; i < n; i++) {
    g[i] = (px[i * 4] + px[i * 4 + 1] + px[i * 4 + 2]) / 3.0;
  }
  final Float64List s1 = Float64List((w + 1) * (h + 1));
  final Float64List s2 = Float64List((w + 1) * (h + 1));
  for (int y = 0; y < h; y++) {
    double r1 = 0, r2 = 0;
    for (int x = 0; x < w; x++) {
      final double v = g[y * w + x];
      r1 += v;
      r2 += v * v;
      s1[(y + 1) * (w + 1) + x + 1] = s1[y * (w + 1) + x + 1] + r1;
      s2[(y + 1) * (w + 1) + x + 1] = s2[y * (w + 1) + x + 1] + r2;
    }
  }
  double box(Float64List s, int x0, int y0, int x1, int y1) =>
      s[y1 * (w + 1) + x1] - s[y0 * (w + 1) + x1] - s[y1 * (w + 1) + x0] + s[y0 * (w + 1) + x0];
  const int r = 4;
  final Int32List heights = Int32List(w);
  int best = 0;
  final List<int> sx = <int>[], sh = <int>[];
  for (int y = 0; y < h; y++) {
    final int y0 = math.max(0, y - r), y1 = math.min(h, y + r + 1);
    for (int x = 0; x < w; x++) {
      final int x0 = math.max(0, x - r), x1 = math.min(w, x + r + 1);
      final double area = ((x1 - x0) * (y1 - y0)).toDouble();
      final double mean = box(s1, x0, y0, x1, y1) / area;
      final double msq = box(s2, x0, y0, x1, y1) / area;
      final double sd = math.sqrt(math.max(0, msq - mean * mean));
      heights[x] = sd > 3.0 ? 0 : heights[x] + 1;
    }
    sx.clear();
    sh.clear();
    for (int x = 0; x <= w; x++) {
      final int cur = x < w ? heights[x] : 0;
      int start = x;
      while (sh.isNotEmpty && sh.last >= cur) {
        final int hh = sh.removeLast();
        final int st = sx.removeLast();
        final int a = hh * (x - st);
        if (a > best) best = a;
        start = st;
      }
      sx.add(start);
      sh.add(cur);
    }
  }
  return best / n;
}

/// The clip-wide void gate.
///
/// A frame is not a clip. The millionaire shipped a defect present for 100.0% of
/// its 24.4 seconds - the largest empty rectangle above 8% on every frame, the
/// longest continuous stretch 24.44 s - and no three-frame check could have said
/// so in a way that decided anything. Measured on the clip, the fix is a fact:
/// 3.9% of the clip now, longest stretch 0.96 s, and that stretch is the empty
/// stage before the light comes up.
///
/// So the rule is about duration, not about a frame:
///   * fail on any continuous stretch above 12% lasting longer than 0.6 s;
///   * measure from 1.2 s, a grace both pieces declare, because an empty stage
///     before the light is a fade-in and not a hole. Do not lengthen it to make
///     something pass - a piece that needs more than 1.2 s to have content is
///     the defect;
///   * prove the piece is not vacuous: content must be there by 1.2 s and hold
///     for at least 85% of the clip after it;
///   * print the 8% share and the peak every run, because that is how drift is
///     seen before it becomes a failure.
const double kHardShare = 12.0;
const double kHardDuration = 0.6;
const double kGrace = 1.2;
const double kContentOnFloor = 0.85;
const double kStep = 0.04;

void main() {
  setUpAll(() async {
    await loadTestFonts();
  });

  for (final String mode in <String>['millionaire', 'quiz']) {
  testWidgets('the $mode clip holds its frame', (WidgetTester tester) async {
    final double total = mode == 'quiz' ? 18.64 : 24.40;
    tester.view.physicalSize = const Size(800, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Widget stage(double at) {
      if (mode == 'quiz') {
        const QuizMode m = QuizMode();
        final List<String> c = QuizExplainCaption.clausesOf(<String>[QuizStrings.explainer]);
        final int i = QuizExplainCaption.indexAt(at);
        return QuizExplainStage(
          seconds: at,
          title: m.title,
          accent: m.accent.color,
          sentence: c[i.clamp(0, c.length - 1)],
          sentenceIndex: i,
        );
      }
      const MillionaireMode m = MillionaireMode();
      final List<String> c = MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);
      final int i = MillionaireExplainCaption.indexAt(at);
      return MillionaireExplainStage(
        seconds: at,
        title: m.title,
        accent: m.accent.color,
        sentence: c[i.clamp(0, c.length - 1)],
        sentenceIndex: i,
      );
    }

    final List<({double t, double share})> series = <({double t, double share})>[];
    bool first = true;
    for (double at = 0.0; at <= total; at += kStep) {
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
            backgroundColor: const Color(0xFF060911),
            body: Center(
              child: SizedBox.fromSize(
                size: _box,
                child: RepaintBoundary(key: _shot, child: stage(at)),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(Duration(milliseconds: first ? 400 : 20));
      });
      first = false;
      await tester.pump();
      final RenderRepaintBoundary b = tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
      late double share;
      await tester.runAsync(() async {
        final ui.Image image = await b.toImage(pixelRatio: 1);
        final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        share = _largestShare(
          data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          image.width,
          image.height,
        );
        image.dispose();
      });
      series.add((t: at, share: share));
    }

    final List<({double t, double share})> measured =
        series.where((({double t, double share}) f) => f.t >= kGrace).toList();
    expect(measured, isNotEmpty, reason: 'the sweep measured nothing after the grace, so this check did not run');
    final double atGrace = measured.first.share;
    final double contentOn =
        measured.where((({double t, double share}) f) => f.share * 100 <= kHardShare).length / measured.length;
    final ({double t, double share}) peak =
        measured.reduce((({double t, double share}) a, ({double t, double share}) b) => a.share >= b.share ? a : b);
    final double eightShare =
        measured.where((({double t, double share}) f) => f.share * 100 > 8.0).length / measured.length;

    final List<String> longVoids = <String>[];
    int run = 0;
    double runStart = 0;
    for (final ({double t, double share}) f in measured) {
      if (f.share * 100 > kHardShare) {
        if (run == 0) runStart = f.t;
        run++;
      } else {
        if (run * kStep > kHardDuration) {
          longVoids.add('t=${runStart.toStringAsFixed(2)} for ${(run * kStep).toStringAsFixed(2)}s');
        }
        run = 0;
      }
    }
    if (run * kStep > kHardDuration) {
      longVoids.add('t=${runStart.toStringAsFixed(2)} for ${(run * kStep).toStringAsFixed(2)}s');
    }

    debugPrint(
      'clip $mode: content ${(atGrace * 100).toStringAsFixed(1)}% at ${kGrace}s, '
      'content-on ${(contentOn * 100).toStringAsFixed(1)}%, '
      'above 8% for ${(eightShare * 100).toStringAsFixed(1)}% of the clip, '
      'peak ${(peak.share * 100).toStringAsFixed(1)}% at t=${peak.t.toStringAsFixed(2)}',
    );
    debugPrint('clip $mode: over ${kHardShare.toStringAsFixed(0)}% for longer than ${kHardDuration}s: '
        '${longVoids.isEmpty ? 'none' : longVoids.join(', ')}');

    expect(
      atGrace * 100,
      lessThanOrEqualTo(kHardShare),
      reason: 'the $mode piece has no content at ${kGrace}s: ${(atGrace * 100).toStringAsFixed(1)}% of the '
          'frame is one empty rectangle. A piece that needs longer than the grace before it has content is '
          'the defect, not the grace.',
    );
    expect(
      contentOn,
      greaterThanOrEqualTo(kContentOnFloor),
      reason: 'the $mode piece holds content for only ${(contentOn * 100).toStringAsFixed(1)}% of the clip '
          'after the grace, under the ${(kContentOnFloor * 100).toStringAsFixed(0)}% floor.',
    );
    expect(
      longVoids,
      isEmpty,
      reason: 'the $mode piece holds ${kHardShare.toStringAsFixed(0)}%+ empty for longer than '
          '${kHardDuration}s: ${longVoids.join(', ')}. That is a hole a player reads, not a transition.',
    );
  });
  }
}
