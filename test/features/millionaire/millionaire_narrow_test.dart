import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_medal_row.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts, settleImages;

/// The longest question the bank actually holds, with choices as long as a
/// family will meet, on the smallest phone the app runs on.
const String kLongest =
    'أي من هذه المنتخبات العربية لم يزدها البرازيلي كارلوس ألبرتو باريرا في كأس العالم لكرة القدم؟';

/// A narrow phone is a layout, not a smaller copy.
///
/// At 320x568 the column overflowed by 70 px before the question even grew: the
/// rail, the gutters and the bottom inset are measured for 412. The band gives
/// up height on a short screen first, the rail and gutters narrow, the plates
/// shorten, and the question takes the lines it needs - a clipped question is a
/// different question.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  testWidgets('the longest question fits a 320x568 phone', (WidgetTester tester) async {
    final MillionaireRound dealt = bank.deal(random: Random(11));
    final MillionaireRound round = MillionaireRound(
      questions: <MillionaireQuestion>[
        MillionaireQuestion(
          id: 'longest',
          prompt: kLongest,
          choices: const <String>[
            'المغرب والجزائر وتونس',
            'مصر والسودان وليبيا',
            'السعودية والإمارات وقطر',
            'الأردن ولبنان وسوريا',
          ],
          correctIndex: 0,
          category: dealt.questions.first.category,
          tier: dealt.questions.first.tier,
        ),
        ...dealt.questions.skip(1),
      ],
    );

    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final MillionaireGame game = MillionaireGame(bank: bank, round: round, random: Random(11));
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
        home: Scaffold(body: MillionaireQuestionScreen(game: game)),
      ),
    );
    await tester.pump();
    await settleImages(tester);
    await tester.pump();

    expect(
      tester.takeException(),
      isNull,
      reason: 'the column must not overflow on a 320 px phone',
    );

    const Size screen = Size(320, 568);
    final List<Rect> plates = <Rect>[
      for (int i = 0; i < 5; i++) tester.getRect(find.byType(LozengePlate).at(i)),
    ];
    for (int i = 0; i < plates.length; i++) {
      expect(
        plates[i].bottom,
        lessThanOrEqualTo(screen.height),
        reason: 'plate $i runs off the bottom of the screen',
      );
      if (i > 0) {
        expect(
          plates[i].top,
          greaterThanOrEqualTo(plates[i - 1].bottom),
          reason: 'plate $i overlaps plate ${i - 1}',
        );
      }
    }

    // The question is the one thing on the screen that may not be cut: the whole
    // prompt has to be laid out, not ellipsised to fit.
    // The plate holds two lines now — the question number above the question —
    // so the paragraph under test is the last one, the prompt itself.
    final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.byType(LozengePlate).first, matching: find.byType(RichText)).last,
    );
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: 'the question is cut: «$kLongest» is not the question on the glass',
    );

    final Rect medals = tester.getRect(find.byType(MillionaireMedalRow));
    expect(medals.bottom, lessThanOrEqualTo(screen.height));
    expect(
      medals.top,
      greaterThanOrEqualTo(plates.last.bottom),
      reason: 'the medals cover an answer',
    );

    // Every lifeline, by count first: four labels have to be found before any of
    // them is measured, or a finder that matches nothing reads as a pass.
    final List<String> labels = <String>[
      for (final MillionaireLifeline lifeline in game.lifelines)
        MillionaireMedalRow.labelOf(lifeline),
    ];
    expect(labels.length, 4);
    for (final String label in labels) {
      expect(find.text(label), findsOneWidget, reason: 'the label «$label» is not on the glass');
    }

    const double railWidth = 96;
    for (final MillionaireLifeline lifeline in game.lifelines) {
      final Finder medal = find.byKey(Key('lifeline.${lifeline.name}'));
      final Rect r = tester.getRect(medal);
      expect(
        r.left,
        greaterThanOrEqualTo(railWidth),
        reason: '${lifeline.name} starts under the rail',
      );
      expect(
        r.right,
        lessThanOrEqualTo(screen.width),
        reason: '${lifeline.name} runs off the right edge',
      );

      final Rect labelRect = tester.getRect(find.text(MillionaireMedalRow.labelOf(lifeline)));
      expect(
        labelRect.bottom,
        lessThanOrEqualTo(medals.bottom),
        reason: 'the label on ${lifeline.name} is drawn past the bottom of its row',
      );
    }

    // And it is a button, not a picture: each lifeline, pressed in a run of its
    // own, has to spend itself. One tap proves one widget; four prove the row.
    for (final MillionaireLifeline lifeline in game.lifelines) {
      final MillionaireGame fresh = MillionaireGame(bank: bank, round: round, random: Random(11));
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
          home: Scaffold(body: MillionaireQuestionScreen(game: fresh)),
        ),
      );
      await tester.pump();
      await settleImages(tester);
      await tester.pump();

      final Finder button = find.byKey(Key('lifeline.${lifeline.name}'));
      expect(button, findsOneWidget, reason: '${lifeline.name} is not on the glass');
      await tester.tap(button);
      // The question screen never settles: it has a clock on it. Fixed pumps,
      // long enough for the dialog to arrive and to leave.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // A lifeline asks first: one tap under a thumb and there is one of each.
      await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(fresh.isUsed(lifeline), isTrue, reason: '${lifeline.name} did not respond to a press');
    }
  });
}
