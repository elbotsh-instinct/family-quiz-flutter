import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_sfx.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_medal_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;

Widget frame(Widget child, {required double gestureBar}) {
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
    // The system's own reserve, which is what the row has to sit above. It is
    // applied here rather than inside a SafeArea, because a SafeArea consumes the
    // inset before the screen can read it.
    home: Builder(
      builder: (BuildContext context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          viewPadding: EdgeInsets.only(bottom: gestureBar),
          padding: EdgeInsets.only(bottom: gestureBar),
        ),
        child: Scaffold(
          backgroundColor: AppColors.ink,
          body: WarmBackground(accent: ModeAccent.sapphire, child: child),
        ),
      ),
    ),
  );
}

/// The medals row sat 34 logical pixels above the bottom of the screen whatever
/// the device reserved for itself, so on a phone with a gesture bar the row was
/// under it. The 34 is the gap; the inset is the system's.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  MillionaireGame openRun() => MillionaireGame(
    bank: bank,
    round: bank.deal(random: Random(11)),
    random: Random(11),
  )..setName('يوسف');

  testWidgets('the medals row clears the gesture bar', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const double bar = 40;
    await tester.pumpWidget(
      frame(MillionaireQuestionScreen(game: openRun(), sfx: const SilentSfx()), gestureBar: bar),
    );
    await tester.pump();

    final Positioned row = tester.widget<Positioned>(
      find.ancestor(of: find.byType(MillionaireMedalRow), matching: find.byType(Positioned)).first,
    );
    // 34 is the gap the row had on its own; the bar is added on top of it.
    expect(row.bottom, 34 + bar);
  });

  testWidgets('and with no bar it keeps the gap it always had', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      frame(MillionaireQuestionScreen(game: openRun(), sfx: const SilentSfx()), gestureBar: 0),
    );
    await tester.pump();

    final Positioned row = tester.widget<Positioned>(
      find.ancestor(of: find.byType(MillionaireMedalRow), matching: find.byType(Positioned)).first,
    );
    expect(row.bottom, 34);
  });
}
