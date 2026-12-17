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

/// A run kept on disk can come back in the middle of its own silence, and the
/// screen has to pick the beat up from the run's state. The reveal is scheduled
/// by the transition into `locked`; a screen built on a run that is already
/// locked never sees that transition, so before this guard the answer stayed
/// locked for good: the plates are dead while a question is locked, and nothing
/// else on the screen can move the run on.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  MillionaireGame lockedRun() {
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');
    expect(game.pick(0), isTrue);
    expect(game.lock(), isTrue);
    expect(game.phase, MillionairePhase.locked);
    return game;
  }

  Future<void> runTheBeat(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(MillionaireTiming.silence);
    await tester.pump(MillionaireTiming.flash);
    await tester.pump(MillionaireTiming.wrongHold + MillionaireTiming.revealHold);
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('a run built in the silence turns its answer over', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final MillionaireGame game = lockedRun();
    final _Recorder sfx = _Recorder();
    await tester.pumpWidget(frame(MillionaireQuestionScreen(game: game, sfx: sfx)));
    await runTheBeat(tester);

    expect(
      game.phase,
      isNot(MillionairePhase.locked),
      reason: 'the answer turns on its own, from the state the screen was built on',
    );
    expect(sfx.cues, contains(MillionaireCue.reveal), reason: 'and the beat really ran');
  });
}
