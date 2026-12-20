@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_explain_stage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/painted.dart';
import '../support/test_harness.dart';

/// The two pieces, recorded: one PNG per frame, at a fixed step, in real time.
///
/// The stage's clock is a number, so the piece can be walked at any rate. This
/// walks it at 1/30 s and writes every frame, which is the only way a reviewer
/// can see the parts that last a hundred milliseconds - an overshoot, a
/// cross-fade, a digit rolling - which stills land either side of.
///
///   REC_MODE=quiz REC_FROM=0 REC_TO=6 REC_DIR=/tmp/rec/quiz \
///     flutter test --run-skipped -t golden test/visual/explain_record_test.dart
///
/// The range is a chunk so a long piece can be walked in pieces and the PNG
/// sequence concatenated by its own frame numbers: a frame is always named for
/// its time, so chunk two continues chunk one without a gap.
const Key _shot = Key('explain.record.shot');

String _env(String key, String fallback) => Platform.environment[key] ?? fallback;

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

void main() {
  final String mode = _env('REC_MODE', 'quiz');
  final double from = double.parse(_env('REC_FROM', '0'));
  final double to = double.parse(_env('REC_TO', '1'));
  final String dir = _env('REC_DIR', '/tmp/rec/$mode');
  final int fps = int.parse(_env('REC_FPS', '30'));

  setUpAll(() async {
    await loadTestFonts();
    // The host paints nothing until his atlas decodes, and a fake clock never
    // lands it: without this the recording would show an empty box where he
    // stands and a reviewer would call it a missing host.
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
    Directory(dir).createSync(recursive: true);
  });

  testWidgets('record $mode ${from}s-${to}s', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final List<String> quizClauses = QuizExplainCaption.clausesOf(<String>[QuizStrings.explainer]);
    final List<String> millionaireClauses =
        MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);
    final bool isQuiz = mode == 'quiz';
    // One instance of each mode, so the title and the accent are the mode's own
    // and not a literal typed into the harness.
    const QuizMode quizMode = QuizMode();
    const MillionaireMode millionaireMode = MillionaireMode();
    final List<String> clauses = isQuiz ? quizClauses : millionaireClauses;

    final int first = (from * fps).round();
    final int last = (to * fps).round();
    for (int i = first; i < last; i++) {
      final double t = i / fps;
      final int index = isQuiz ? QuizExplainCaption.indexAt(t) : MillionaireExplainCaption.indexAt(t);
      final String sentence = clauses[index.clamp(0, clauses.length - 1)];
      await tester.pumpWidget(
        _frame(
          isQuiz
              ? QuizExplainStage(
                  seconds: t,
                  title: quizMode.title,
                  accent: quizMode.accent.color,
                  sentence: sentence,
                  sentenceIndex: index,
                )
              : MillionaireExplainStage(
                  seconds: t,
                  title: millionaireMode.title,
                  accent: millionaireMode.accent.color,
                  sentence: sentence,
                  sentenceIndex: index,
                ),
        ),
      );
      // The recording is the source of the videos: a frame that painted one
      // flat colour is a black hole in the finished piece, and nothing else in
      // this loop would notice.
      await expectPainted(tester, _shot, reason: 'frame $i painted one flat colour');
      final RenderRepaintBoundary boundary =
          tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final ui.Image image = await boundary.toImage(pixelRatio: 2);
        final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/frame_${i.toString().padLeft(5, '0')}.png').writeAsBytesSync(
          data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        image.dispose();
      });
    }
  });
}
