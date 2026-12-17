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
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;

Widget frame(Widget child) {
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
      body: WarmBackground(accent: ModeAccent.sapphire, child: SafeArea(child: child)),
    ),
  );
}

class _Recorder implements MillionaireSfx {
  final List<MillionaireCue> cues = <MillionaireCue>[];

  @override
  void play(MillionaireCue cue) => cues.add(cue);
}

/// The ending cue belongs to the end screen.
///
/// The mode hands a finished run straight to MillionaireEndScreen, which plays
/// the cue for the outcome it actually is: applause for a win or a walk, the
/// sting for a fall. The question screen used to play `bank` on every ending -
/// applause on a fall - and then the end screen played its own cue on top of it.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  Future<void> runTheBeat(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(MillionaireTiming.silence);
    await tester.pump(MillionaireTiming.flash);
    await tester.pump(MillionaireTiming.wrongHold + MillionaireTiming.revealHold);
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('a run that finishes on screen plays no ending cue here', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    // Built while the question is still open, so the run finishes through the
    // screen's own beat rather than arriving already locked.
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');
    final _Recorder sfx = _Recorder();
    await tester.pumpWidget(frame(MillionaireQuestionScreen(game: game, sfx: sfx)));
    await tester.pump();
    game.pick(0);
    game.lock();
    await runTheBeat(tester);
    expect(game.phase, MillionairePhase.finished, reason: 'the run ends on this screen');

    // The mode hands the finished run to MillionaireEndScreen, which plays the
    // ending cue for the outcome it actually is. A cue played here lands on top
    // of that one, and on a fall it is the wrong sound altogether.
    expect(sfx.cues, isNot(contains(MillionaireCue.bank)));
  });
}
