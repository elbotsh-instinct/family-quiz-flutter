import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_room.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/frame_assertions.dart';
import '../../support/test_harness.dart' show loadTestFonts;

/// The play screen, measured against its own empty room.
///
/// A bare row is a row that matches the same screen painted with nothing in its
/// slot — not a row that matches a colour. The room is a gradient, so a colour
/// test reports every screen as full and cannot fail; this compares against the
/// room captured empty, which is what makes the answer a measurement.
///
/// Measured: **0 px** of the 915 px screen shows nothing but the room. The four
/// gaps between the plates are 38.4 px each and none of them is bare — the
/// ambient glow and the medals' shadow reach into every one.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  Widget chrome(Widget child) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('ar', 'EG'),
    supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (BuildContext context, Widget? inner) =>
        Directionality(textDirection: TextDirection.rtl, child: inner ?? const SizedBox.shrink()),
    home: Scaffold(body: child),
  );

  /// The set, at the size the phone gives it, with an empty slot.
  Widget room(Widget child) => MillionaireRoom(
    stageHeight: 915 * 0.36,
    dim: const AlwaysStoppedAnimation<double>(0),
    level: 1,
    beat: 0,
    child: child,
  );

  testWidgets('the guard fails on a room with nothing in it', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // The proof that the guard is a guard: the same room with an empty slot is
    // bare from top to bottom, and it has to say so.
    final BareChrome reference = await captureBareChrome(
      tester,
      chrome(room(const SizedBox.shrink())),
    );
    await expectLater(
      () => expectNoEmptyBand(tester, reference, chrome(room(const SizedBox.shrink()))),
      throwsA(isA<TestFailure>()),
    );
  });

  testWidgets('the play screen has no bare band', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    );
    final BareChrome reference = await captureBareChrome(
      tester,
      chrome(room(const SizedBox.shrink())),
    );
    await expectNoEmptyBand(tester, reference, chrome(MillionaireQuestionScreen(game: game)));
  });
}
