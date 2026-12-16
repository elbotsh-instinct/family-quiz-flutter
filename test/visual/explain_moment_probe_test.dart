@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_explain_stage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

const Key _shot = Key('explain.moment.shot');

void main() {
  setUpAll(() async {
    await prepareTestApp();
  });

  testWidgets('the failing moment, as a picture', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final List<String> clauses = QuizExplainCaption.clausesOf(<String>[QuizStrings.explainer]);
    const double moment = 1.55;

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: Scaffold(
        backgroundColor: AppColors.ink,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: RepaintBoundary(
              key: _shot,
              child: QuizExplainStage(
                seconds: moment,
                title: 'كويز العيلة',
                accent: AppColors.brass,
                sentence: clauses[QuizExplainCaption.indexAt(moment).clamp(0, clauses.length - 1)],
                sentenceIndex: QuizExplainCaption.indexAt(moment),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();

    final RenderRepaintBoundary boundary =
        tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
    final ui.Image image = (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
    final ByteData? png = await tester.runAsync<ByteData?>(() => image.toByteData(format: ui.ImageByteFormat.png));
    Directory('/tmp').createSync(recursive: true);
    File('/tmp/explain-moment.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
