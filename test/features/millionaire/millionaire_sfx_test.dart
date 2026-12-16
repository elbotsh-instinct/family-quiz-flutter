import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_sfx.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/millionaire_timing.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_medal_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;

/// The sound, checked at the only place it can be checked before there is any
/// audio: the moments the screen asks for a cue.
///
/// A cue that is never asked for is a sound that never plays, and nobody would
/// notice until the audio lane's files landed and half the show stayed silent.
/// So the screen is driven through a whole beat and the recorder is compared
/// against the order the show happens in.
class _Recorder implements MillionaireSfx {
  final List<MillionaireCue> cues = <MillionaireCue>[];

  @override
  void play(MillionaireCue cue) => cues.add(cue);
}

void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  testWidgets('a whole beat asks for the show\'s cues in order', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final _Recorder sfx = _Recorder();
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: MillionaireQuestionScreen(game: game, sfx: sfx),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(sfx.cues, contains(MillionaireCue.questionIn));

    game.pick(game.question!.correctIndex);
    await tester.pump();
    expect(sfx.cues, contains(MillionaireCue.pick));

    game.lock();
    await tester.pump();
    expect(sfx.cues, contains(MillionaireCue.lock));

    // The silence is 2.4 s; the reveal follows it.
    await tester.pump(MillionaireTiming.silence + MillionaireTiming.dim);
    await tester.pump(MillionaireTiming.flash + MillionaireTiming.revealHold);
    await tester.pump();
    expect(sfx.cues, contains(MillionaireCue.reveal));
    expect(sfx.cues, contains(MillionaireCue.right), reason: 'the pick was the right one');

    await tester.pump(MillionaireTiming.revealHold);
    game.next();
    await tester.pump();
    expect(sfx.cues, contains(MillionaireCue.climb), reason: 'the light moves up a rung');
    expect(
      sfx.cues.where((MillionaireCue cue) => cue == MillionaireCue.questionIn).length,
      2,
      reason: 'a new question is a new cue',
    );
  });

  test('every cue the show names has a sound, and the file is on disk', () {
    for (final MillionaireCue cue in MillionaireCue.values) {
      final SoundCue? sound = MillionaireSoundSfx.cues[cue];
      expect(sound, isNotNull, reason: '${cue.name} is named by the show and maps to no sound');
      final String? asset = SoundService.cueAssets[sound];
      expect(asset, isNotNull, reason: '${cue.name} maps to ${sound!.name}, which has no file');
      expect(
        File(asset!).existsSync(),
        isTrue,
        reason: '${cue.name} maps to $asset, which is not in assets/audio',
      );
    }
  });

  testWidgets('a spent lifeline is a cue, not only a line of text', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final _Recorder sfx = _Recorder();
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: MillionaireQuestionScreen(game: game, sfx: sfx),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.audience)).first);
    await tester.pump();
    // A lifeline asks before it spends: answer the confirm the medal puts up.
    await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
    await tester.pump();

    expect(sfx.cues, contains(MillionaireCue.lifeline));

    // The poll has its own two moments: the room starts voting with the medal,
    // and settles when the last bar stops. They are asked for before there is
    // any audio, because a cue nobody asks for is a sound that never plays.
    expect(
      sfx.cues.sublist(sfx.cues.length - 2),
      <MillionaireCue>[MillionaireCue.lifeline, MillionaireCue.crowdMurmur],
      reason: 'the murmur is asked for with the lifeline, in that order',
    );
    expect(sfx.cues, isNot(contains(MillionaireCue.crowdSettle)));

    await tester.pump(MillionaireTiming.audienceGrow);
    await tester.pump(MillionaireTiming.audienceStagger * 3);
    await tester.pump(MillionaireTiming.audienceSettle);
    await tester.pump(const Duration(milliseconds: 16));

    expect(sfx.cues.last, MillionaireCue.crowdSettle, reason: 'the bars have filled');
  });

  testWidgets('the phone lifeline rings before the friend answers', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final _Recorder sfx = _Recorder();
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: MillionaireQuestionScreen(game: game, sfx: sfx),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text(MillionaireMedalRow.labelOf(MillionaireLifeline.phone)).first);
    await tester.pump();
    await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
    await tester.pump();

    expect(
      sfx.cues,
      contains(MillionaireCue.phoneRing),
      reason: 'the friend\'s phone is the moment; without the ring the lifeline is silent',
    );
  });
}
