@Tags(<String>['golden'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_explain_stage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// How much of the stage is bare, as a fraction of its own rows.
///
/// The instrument is the one that produced 50 of 867 stage rows bare on the quiz
/// piece: the reference is the stage drawn with the room and nothing else, and a
/// row is bare when every pixel of it matches that reference. What it counts is
/// rows, not the longest run, so a piece that scatters three empty bands of 60 px
/// cannot pass by having no single tall one.
///
/// One difference from the version on main, and it is deliberate: the reference
/// is taken at the moment being measured rather than once at zero. Both of these
/// pieces animate their own room (the quiz board recedes, the millionaire studio
/// brightens as the light climbs), and a reference taken at zero reads every lit
/// or dimmed row as content - which is a false green, the exact defect this
/// measurement exists to catch. The cost is that the number is stricter than
/// main's, so it is run both ways on the quiz piece below to show whether the
/// difference changes the answer.
///
///   flutter test --run-skipped -t golden test/visual/explain_bare_rows_test.dart
const Key _shot = Key('bare.rows.shot');

Widget _frame(Widget stage) {
  return MaterialApp(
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
      backgroundColor: AppColors.ink,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: RepaintBoundary(key: _shot, child: stage),
        ),
      ),
    ),
  );
}

Future<(Uint8List, int, int)> _pixels(WidgetTester tester) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
  late Uint8List bytes;
  late int w;
  late int h;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage();
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    w = image.width;
    h = image.height;
    image.dispose();
  });
  return (bytes, w, h);
}

/// What a row is, and why there are three numbers.
///
/// `bare` is main's rule: a row is bare when every pixel of it matches the room.
/// It is kept because 50 of 867 was counted that way, and dropping it would make
/// the two trees incomparable.
///
/// It is also not enough on this piece, and that is the finding. A row with the
/// ladder on its left edge and the host on its right edge counts as content from
/// edge to edge, however empty the middle is - so a frame with a third of its
/// area bare measured 12.9%. `most` is the same scan with a row allowed 10% of
/// differing pixels, and `area` is the plain question the eye asks: what share
/// of the stage's pixels match the room. A piece can pass the first and fail the
/// second, and the second is the one a family sees.
class _Bare {
  const _Bare(this.rows, this.longest, this.most, this.area);

  /// Rows identical to the room, edge to edge (main's rule).
  final int rows;

  /// Longest run of those rows.
  final int longest;

  /// Rows that are at least 90% room.
  final int most;

  /// Share of the stage's pixels that are room.
  final double area;
}

_Bare _measure(Uint8List frame, Uint8List reference, int width, int height) {
  int bare = 0;
  int run = 0;
  int longest = 0;
  int most = 0;
  int samePixels = 0;
  final int rowBytes = width * 4;
  for (int y = 0; y < height; y++) {
    int differing = 0;
    final int start = y * rowBytes;
    for (int i = start; i < start + rowBytes; i += 4) {
      if (frame[i] != reference[i] ||
          frame[i + 1] != reference[i + 1] ||
          frame[i + 2] != reference[i + 2]) {
        differing++;
      }
    }
    samePixels += width - differing;
    if (differing == 0) {
      bare++;
      run++;
      if (run > longest) {
        longest = run;
      }
    } else {
      run = 0;
    }
    if (differing <= width ~/ 10) {
      most++;
    }
  }
  return _Bare(bare, longest, most, samePixels / (width * height));
}

void main() {
  setUpAll(() async {
    await loadTestFonts();
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
  });

  Future<(Uint8List, int, int)> shot(WidgetTester tester, Widget stage) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_frame(stage));
    await tester.pump(const Duration(milliseconds: 16));
    return _pixels(tester);
  }

  // Warm the image cache before any measurement.
  //
  // The studio's wall is an Image.asset, and it decodes during the runAsync
  // capture and not before it: the first pump of a file draws a floor with no
  // wall on it. A reference taken on that pump has no wall, and then every wall
  // row of every frame after it differs from the reference and is counted as
  // content - which is how a frame with a third of the screen empty measured
  // 12.5% bare. Two throwaway shots leave the cache hot for both sides.
  Future<void> warm(WidgetTester tester) async {
    await shot(
      tester,
      const MillionaireExplainStage(
        seconds: 0,
        title: 'مسابقات المليونير',
        accent: AppColors.brass,
        sentence: '',
        sentenceIndex: 0,
        bare: true,
      ),
    );
    await shot(
      tester,
      const MillionaireExplainStage(
        seconds: 0,
        title: 'مسابقات المليونير',
        accent: AppColors.brass,
        sentence: '',
        sentenceIndex: 0,
      ),
    );
  }

  testWidgets('quiz explainer: bare rows', (WidgetTester tester) async {
    await warm(tester);
    final List<String> clauses = QuizExplainCaption.clausesOf(<String>[QuizStrings.explainer]);
    String line(double at) =>
        clauses[QuizExplainCaption.indexAt(at).clamp(0, clauses.length - 1)];

    // The zero-moment reference: main's instrument, for the comparison.
    final (Uint8List zeroRef, int zw, int zh) = await shot(
      tester,
      const QuizExplainStage(
        seconds: 0,
        title: 'كويز العيلة',
        accent: AppColors.brass,
        sentence: '',
        sentenceIndex: 0,
        bare: true,
      ),
    );

    int bareTotal = 0;
    int bareZeroRef = 0;
    int mostTotal = 0;
    double areaTotal = 0;
    int moments = 0;
    int worst = 0;
    double worstAt = 0;
    for (double at = 0; at <= 18.64; at += 0.25) {
      final (Uint8List room, _, _) = await shot(
        tester,
        QuizExplainStage(
          seconds: at,
          title: 'كويز العيلة',
          accent: AppColors.brass,
          sentence: line(at),
          sentenceIndex: QuizExplainCaption.indexAt(at),
          bare: true,
        ),
      );
      final (Uint8List frame, int w, int h) = await shot(
        tester,
        QuizExplainStage(
          seconds: at,
          title: 'كويز العيلة',
          accent: AppColors.brass,
          sentence: line(at),
          sentenceIndex: QuizExplainCaption.indexAt(at),
        ),
      );
      expect((w, h), (zw, zh));
      final _Bare m = _measure(frame, room, w, h);
      final _Bare m0 = _measure(frame, zeroRef, w, h);
      bareTotal += m.rows;
      bareZeroRef += m0.rows;
      mostTotal += m.most;
      areaTotal += m.area;
      moments++;
      if (m.rows > worst) {
        worst = m.rows;
        worstAt = at;
      }
      debugPrint('BARE quiz t=${at.toStringAsFixed(2)} rows=${m.rows} of $h '
          '(${(m.rows / h * 100).toStringAsFixed(1)}%) most=${m.most} '
          'area=${(m.area * 100).toStringAsFixed(1)}% longest=${m.longest} '
          'zeroRef=${m0.rows}');
    }
    final int rows = zh * moments;
    debugPrint('BARE quiz SUMMARY rows ${(bareTotal / rows * 100).toStringAsFixed(1)}% '
        '($bareTotal of $rows rows over $moments moments), 90%-room rows '
        '${(mostTotal / rows * 100).toStringAsFixed(1)}%, area bare '
        '${(areaTotal / moments * 100).toStringAsFixed(1)}%, worst $worst rows at '
        '${worstAt.toStringAsFixed(2)}; zero-reference instrument '
        '${(bareZeroRef / rows * 100).toStringAsFixed(1)}%');
  });

  testWidgets('millionaire explainer: bare rows', (WidgetTester tester) async {
    await warm(tester);
    final List<String> clauses =
        MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);
    String line(double at) =>
        clauses[MillionaireExplainCaption.indexAt(at).clamp(0, clauses.length - 1)];

    int bareTotal = 0;
    int mostTotal = 0;
    double areaTotal = 0;
    int moments = 0;
    int worst = 0;
    double worstAt = 0;
    for (double at = 0; at <= 24.40; at += 0.25) {
      final (Uint8List room, _, _) = await shot(
        tester,
        MillionaireExplainStage(
          seconds: at,
          title: 'مسابقات المليونير',
          accent: AppColors.brass,
          sentence: line(at),
          sentenceIndex: MillionaireExplainCaption.indexAt(at),
          bare: true,
        ),
      );
      final (Uint8List frame, int w, int h) = await shot(
        tester,
        MillionaireExplainStage(
          seconds: at,
          title: 'مسابقات المليونير',
          accent: AppColors.brass,
          sentence: line(at),
          sentenceIndex: MillionaireExplainCaption.indexAt(at),
        ),
      );
      final _Bare m = _measure(frame, room, w, h);
      bareTotal += m.rows;
      mostTotal += m.most;
      areaTotal += m.area;
      moments++;
      if (m.rows > worst) {
        worst = m.rows;
        worstAt = at;
      }
      debugPrint('BARE millionaire t=${at.toStringAsFixed(2)} rows=${m.rows} of $h '
          '(${(m.rows / h * 100).toStringAsFixed(1)}%) most=${m.most} '
          'area=${(m.area * 100).toStringAsFixed(1)}% longest=${m.longest}');
    }
    final int rows = 867 * moments;
    debugPrint('BARE millionaire SUMMARY rows '
        '${(bareTotal / rows * 100).toStringAsFixed(1)}% ($bareTotal of $rows rows '
        'over $moments moments), 90%-room rows '
        '${(mostTotal / rows * 100).toStringAsFixed(1)}%, area bare '
        '${(areaTotal / moments * 100).toStringAsFixed(1)}%, worst $worst rows at '
        '${worstAt.toStringAsFixed(2)}');
  });
}
