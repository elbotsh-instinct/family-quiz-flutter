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

import '../support/frame_assertions.dart';
import '../support/test_harness.dart';

/// Frames of the two mode explainers, written to disk so they can be looked at.
///
/// This is not a comparison test and it has no baselines: the animation's clock
/// is a number, so every moment of the piece can be asked for by name, and a
/// capture of that moment is the only honest way to judge it. It is tagged
/// `golden` so an ordinary run never writes files.
///
///   flutter test --run-skipped -t golden test/visual/explain_frames_test.dart
///
/// Frames land in /tmp/explain-frames/. The frame the stage is drawn into is the
/// one the seam's page gives it: the ink scaffold, the safe area and the page's
/// own 24 dp padding, at 412x915, which is the size the app is drawn against.
const String _outDir = '/tmp/explain-frames';
const Key _shot = Key('explain.frame.shot');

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

Future<void> _shoot(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    final File file = File('$_outDir/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    await loadTestFonts();
    // The host loads his own atlas and paints nothing until the decode lands,
    // and a fake clock never lands it. Without this every frame of both pieces
    // would show an empty box where the host stands, which is the failure
    // docs/render-harness.md was written about.
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
    Directory(_outDir).createSync(recursive: true);
  });

  Future<void> capture(
    WidgetTester tester,
    String mode,
    String name,
    Widget Function() stage,
  ) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_frame(stage()));
    await tester.pump(const Duration(milliseconds: 16));
    await _shoot(tester, '${mode}_$name');
  }

  testWidgets('quiz explainer frames', (WidgetTester tester) async {
    // The bare plate: at 0 the stage has painted its room and nothing else, so
    // this is the reference the band guard measures every other frame against.
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // The words the page would be showing at each moment, from the same helper
    // the page uses: a harness that hands every frame one sentence is a harness
    // that hides the caption changing, which is exactly what went wrong once.
    final List<String> quizClauses = QuizExplainCaption.clausesOf(<String>[QuizStrings.explainer]);
    String quizLine(double at) =>
        quizClauses[QuizExplainCaption.indexAt(at).clamp(0, quizClauses.length - 1)];

    // The reference is the stage with NOTHING drawn - the room and not even the
    // caption card. A reference that draws the card measures the card's own rect
    // as bareness, which is a hole in the mask by another name: the card is
    // content and always was.
    final BareChrome bare = await captureBareChrome(
      tester,
      _frame(
        const QuizExplainStage(
          seconds: 0,
          title: 'كويز العيلة',
          accent: AppColors.brass,
          sentence: '',
          sentenceIndex: 0,
          bare: true,
        ),
      ),
    );

    // Every frame of the board phase, against the empty plate: a band of nothing
    // is a red test, not a judgement call. The question phase is left out on
    // purpose - its own card covers the plate, so the reference would be the
    // card, and a card that is right is still 40% of the screen by design.
    for (final double moment in <double>[1.55, 2.90, 3.95, 5.10, 6.70, 8.60]) {
      final Widget framed = _frame(
        QuizExplainStage(
          seconds: moment,
          title: 'كويز العيلة',
          accent: AppColors.brass,
          sentence: quizLine(moment),
          sentenceIndex: QuizExplainCaption.indexAt(moment),
        ),
      );
      await tester.pumpWidget(framed);
      await tester.pump();
      // The stage's own box, not the 915-row frame: the page's 24 dp padding is
      // the page's business, and a guard that counts its container as bareness
      // is measuring itself.
      final Rect stageBox = tester.getRect(find.byType(QuizExplainStage));
      await expectNoEmptyBand(tester, bare, framed, share: 0.14, region: stageBox);
    }

    // The control, because a scan is a measurement and a measurement that cannot
    // fail is not one. This renders a frame that is deliberately almost empty -
    // one block at the top and nothing under it - against the same reference, and
    // requires the scan to say so. My first reference painted the room gradient
    // without the room layer and read 0.0% of 867 rows on six different moments;
    // a control of this shape is what would have caught it.
    {
      final Widget almostEmpty = _frame(
        const SizedBox(
          height: 80,
          child: ColoredBox(color: AppColors.brassSoft),
        ),
      );
      await tester.pumpWidget(almostEmpty);
      await tester.pump();
      final Rect box = tester.getRect(find.byType(SizedBox).last);
      Object? caught;
      try {
        await expectNoEmptyBand(tester, bare, almostEmpty, share: 0.14, region: box);
      } on TestFailure catch (error) {
        caught = error;
      }
      caught ??= tester.takeException();
      expect(caught, isA<TestFailure>(),
          reason: 'a frame with one block and 700 rows of nothing passed the band scan');
    }

    // The assertion the mask structurally cannot make. An opaque caption card
    // over a tile reads as filled to the band scan - it did, at 13.1%, while the
    // board's last row ran 38 px underneath it - so nothing in the mask can tell
    // an overlap from a well-filled frame. The rects can.
    for (final double moment in <double>[1.55, 2.90, 3.95, 5.10, 6.70, 8.60, 9.99, 14.24, 16.48]) {
      await tester.pumpWidget(
        _frame(
          QuizExplainStage(
            seconds: moment,
            title: 'كويز العيلة',
            accent: AppColors.brass,
            sentence: quizLine(moment),
            sentenceIndex: QuizExplainCaption.indexAt(moment),
          ),
        ),
      );
      await tester.pump();
      final Rect board = tester.getRect(find.byKey(const Key('quiz.explain.board')));
      final Rect caption = tester.getRect(find.byKey(const Key('quiz.explain.caption')));
      expect(
        board.overlaps(caption),
        isFalse,
        reason: 'at ${moment}s the board ($board) overlaps the caption card ($caption) by '
            '${board.intersect(caption).height.toStringAsFixed(1)} px. The card is opaque, so '
            'the band scan reads the covered rows as content and passes.',
      );
    }

    const Map<String, double> moments = <String, double>{
      '01_cold_open': 0.45,
      '02_deal': 1.55,
      '03_rows': 2.90,
      '04_easy': 3.95,
      '05_medium': 5.10,
      '06_hard': 6.70,
      '07_teams': 8.60,
      '08_wrong': 10.30,
      '09_steal': 11.60,
      '10_half': 12.75,
      '11_choices': 14.90,
      '12_plates': 16.00,
      '13_halve': 17.30,
      '14_settle': 18.55,
    };
    for (final MapEntry<String, double> moment in moments.entries) {
      await capture(
        tester,
        'quiz',
        moment.key,
        () => QuizExplainStage(
          seconds: moment.value,
          title: 'كويز العيلة',
          accent: AppColors.brass,
          sentence: quizLine(moment.value),
          sentenceIndex: QuizExplainCaption.indexAt(moment.value),
        ),
      );
    }
  });

  testWidgets('millionaire explainer frames', (WidgetTester tester) async {
    final List<String> clauses = MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);
    String millionaireLine(double at) =>
        clauses[MillionaireExplainCaption.indexAt(at).clamp(0, clauses.length - 1)];
    const Map<String, double> moments = <String, double>{
      '01_wake': 0.90,
      '02_climb': 3.40,
      '03_top': 5.60,
      '04_medals': 8.20,
      '05_havens': 10.80,
      '06_fifth': 12.10,
      '07_tenth': 13.20,
      '08_fifteenth': 14.60,
      '09_pause': 15.90,
      '10_fall': 17.40,
      '11_landed': 18.60,
      // Between the fall landing and the withdraw label: the one place the two
      // endings could collapse into one, so it gets a still of its own.
      '12_between': 19.50,
      '12_withdraw': 21.80,
      '13_kept': 23.60,
    };
    for (final MapEntry<String, double> moment in moments.entries) {
      await capture(
        tester,
        'millionaire',
        moment.key,
        () => MillionaireExplainStage(
          seconds: moment.value,
          title: 'مسابقات المليونير',
          accent: AppColors.sapphire,
          sentence: millionaireLine(moment.value),
          sentenceIndex: MillionaireExplainCaption.indexAt(moment.value),
        ),
      );
    }
  });
}
