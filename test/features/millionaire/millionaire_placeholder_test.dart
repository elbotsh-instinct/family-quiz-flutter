import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/widgets/screen_placeholder.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart' show loadTestFonts;

/// The stand-ins the play screen still draws, named.
///
/// The empty band between the top bar and the question bar is not empty: it is
/// the studio backdrop placeholder, painted as a gradient with a dashed border
/// and a caption. The empty-band guard asks "is this bare?" and answers no, so
/// it passed the one thing on the screen that was not real. The placeholder
/// guard asks the right question, and this file holds the mode to it.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  Widget screen(MillionaireGame game) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('ar', 'EG'),
    supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (BuildContext context, Widget? inner) =>
        Directionality(textDirection: TextDirection.rtl, child: inner ?? const SizedBox.shrink()),
    home: Scaffold(body: MillionaireQuestionScreen(game: game)),
  );

  testWidgets('the guard fails on a stand-in, and names it', (WidgetTester tester) async {
    // The proof that the guard is a guard: a skeleton block is drawn and the
    // check has to fail on it, by name, rather than pass because the block has
    // a colour.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: SizedBox(width: 120, child: SkeletonBlock(height: 40))),
        ),
      ),
    );
    expect(
      () => expectNoPlaceholder(tester),
      throwsA(
        isA<TestFailure>().having(
          (TestFailure e) => e.message,
          'message',
          contains('SkeletonBlock'),
        ),
      ),
    );
  });

  testWidgets('the play screen draws no stand-in at all', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    );
    await tester.pumpWidget(screen(game));
    await tester.pump();

    // The studio art is in and the host's dashed slot is behind a development
    // define, so the play screen now answers the third question for real: there
    // is nothing temporary drawn on it. If a stand-in comes back, this fails and
    // names it.
    expectNoPlaceholder(tester);
  });
}
