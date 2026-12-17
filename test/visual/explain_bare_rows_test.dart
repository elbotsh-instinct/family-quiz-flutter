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

bool _rowMatches(Uint8List a, Uint8List b, int width, int y) {
  final int start = y * width * 4;
  for (int i = start; i < start + width * 4; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

/// Bare rows and the longest bare run, against [reference].
(int, int) _measure(Uint8List frame, Uint8List reference, int width, int height) {
  int bare = 0;
  int run = 0;
  int longest = 0;
  for (int y = 0; y < height; y++) {
    if (_rowMatches(frame, reference, width, y)) {
      bare++;
      run++;
      if (run > longest) {
        longest = run;
      }
    } else {
      run = 0;
    }
  }
  return (bare, longest);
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

  testWidgets('quiz explainer: bare rows', (WidgetTester tester) async {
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
      final (int bare, int longest) = _measure(frame, room, w, h);
      final (int bare0, _) = _measure(frame, zeroRef, w, h);
      bareTotal += bare;
      bareZeroRef += bare0;
      moments++;
      if (bare > worst) {
        worst = bare;
        worstAt = at;
      }
      debugPrint('BARE quiz t=${at.toStringAsFixed(2)} rows=$bare of $h '
          '(${(bare / h * 100).toStringAsFixed(1)}%) longest=$longest '
          'zeroRef=$bare0');
    }
    final int rows = zh * moments;
    debugPrint('BARE quiz SUMMARY ${(bareTotal / rows * 100).toStringAsFixed(1)}% '
        '($bareTotal of $rows rows over $moments moments), worst $worst rows at '
        '${worstAt.toStringAsFixed(2)}; zero-reference instrument '
        '${(bareZeroRef / rows * 100).toStringAsFixed(1)}%');
  });

  testWidgets('millionaire explainer: bare rows', (WidgetTester tester) async {
    final List<String> clauses =
        MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);
    String line(double at) =>
        clauses[MillionaireExplainCaption.indexAt(at).clamp(0, clauses.length - 1)];

    int bareTotal = 0;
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
      final (int bare, int longest) = _measure(frame, room, w, h);
      bareTotal += bare;
      moments++;
      if (bare > worst) {
        worst = bare;
        worstAt = at;
      }
      debugPrint('BARE millionaire t=${at.toStringAsFixed(2)} rows=$bare of $h '
          '(${(bare / h * 100).toStringAsFixed(1)}%) longest=$longest');
    }
    final int rows = 867 * moments;
    debugPrint('BARE millionaire SUMMARY '
        '${(bareTotal / rows * 100).toStringAsFixed(1)}% ($bareTotal of $rows rows '
        'over $moments moments), worst $worst rows at ${worstAt.toStringAsFixed(2)}');
  });
}
