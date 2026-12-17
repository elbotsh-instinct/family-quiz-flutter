@Tags(<String>['golden'])
library;

import 'dart:io';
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

/// Writes the reference and the frame it is compared against, so the instrument
/// can be looked at instead of trusted.
///
///   flutter test --run-skipped -t golden test/visual/explain_room_dump_test.dart
const Key _shot = Key('room.dump.shot');
const String _out = '/tmp/explain-room';

Widget _frame(Widget stage) => MaterialApp(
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

void main() {
  setUpAll(() async {
    await loadTestFonts();
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
    Directory(_out).createSync(recursive: true);
  });

  testWidgets('dump the quiz room and the board', (WidgetTester tester) async {
    const double at = 2.90;
    final List<String> quizClauses = QuizExplainCaption.clausesOf(<String>[QuizStrings.explainer]);
    final String line =
        quizClauses[QuizExplainCaption.indexAt(at).clamp(0, quizClauses.length - 1)];
    Future<void> save(String name, Widget stage) async {
      tester.view.physicalSize = const Size(412, 915) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_frame(stage));
      await tester.pump(const Duration(milliseconds: 16));
      final RenderRepaintBoundary boundary =
          tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final ui.Image image = await boundary.toImage(pixelRatio: 2);
        final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/$name.png')
            .writeAsBytesSync(data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        image.dispose();
      });
    }

    await save('q_warm', QuizExplainStage(seconds: at, title: 'كويز العيلة', accent: AppColors.brass, sentence: line, sentenceIndex: QuizExplainCaption.indexAt(at)));
    await save('q_room', QuizExplainStage(seconds: at, title: 'كويز العيلة', accent: AppColors.brass, sentence: line, sentenceIndex: QuizExplainCaption.indexAt(at), bare: true));
    await save('q_frame', QuizExplainStage(seconds: at, title: 'كويز العيلة', accent: AppColors.brass, sentence: line, sentenceIndex: QuizExplainCaption.indexAt(at)));
  });

  testWidgets('dump the room and the frame at the hold', (WidgetTester tester) async {
    Future<void> save(String name, Widget stage) async {
      tester.view.physicalSize = const Size(412, 915) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_frame(stage));
      await tester.pump(const Duration(milliseconds: 16));
      final RenderRepaintBoundary boundary =
          tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final ui.Image image = await boundary.toImage(pixelRatio: 2);
        final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/$name.png')
            .writeAsBytesSync(data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        image.dispose();
      });
    }

    const double at = 15.90;
    final List<String> clauses =
        MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);
    final String line = clauses[MillionaireExplainCaption.indexAt(at).clamp(0, clauses.length - 1)];

    // Warm the cache first, then dump both, so the wall is in both pictures.
    await save(
      'warm',
      MillionaireExplainStage(
        seconds: at,
        title: 'مسابقات المليونير',
        accent: AppColors.brass,
        sentence: line,
        sentenceIndex: MillionaireExplainCaption.indexAt(at),
      ),
    );
    await save(
      'room',
      MillionaireExplainStage(
        seconds: at,
        title: 'مسابقات المليونير',
        accent: AppColors.brass,
        sentence: line,
        sentenceIndex: MillionaireExplainCaption.indexAt(at),
        bare: true,
      ),
    );
    await save(
      'frame',
      MillionaireExplainStage(
        seconds: at,
        title: 'مسابقات المليونير',
        accent: AppColors.brass,
        sentence: line,
        sentenceIndex: MillionaireExplainCaption.indexAt(at),
      ),
    );
  });
}
