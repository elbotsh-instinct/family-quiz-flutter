import 'package:family_quiz/core/audio/narration.dart';
import 'package:family_quiz/core/settings/settings_controller.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/intro/mini_intro.dart';
import 'package:family_quiz/features/minigames/mini_game.dart';
import 'package:family_quiz/features/minigames/minigames_root.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show stubAudioPlugin;

/// The recorded explanation, proved rather than listened to.
///
/// Three things can go wrong with a voiceover and none of them is visible on a
/// screenshot: the wrong clip for the game, a clip that plays when the app is
/// muted, and a sequence whose length is not the recording's. Each one has a
/// test here, and the player is faked so no platform is needed.
void main() {
  setUpAll(stubAudioPlugin);

  setUp(() {
    Narration.newNarrator = AudioNarrator.new;
    Narration.isMuted = () => SettingsController.instance.value.muted;
    MiniSound.reset();
  });

  for (final MiniGame game in kMiniGames) {
    testWidgets('compact lesson controls for ${game.id}', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Narration.newNarrator = _FakeNarrator.new;
      await tester.pumpWidget(frame(_intro(game.id, narrate: true)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('وقّف الشرح'));
      await tester.pump();
      expect(find.byTooltip('كمّل الشرح'), findsOneWidget);
      await tester.tap(find.byTooltip('من الأول'));
      await tester.pump();
      expect(find.byTooltip('وقّف الشرح'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test('كل لعبة في القائمة ليها تعليق مكتوب وتسجيل', () {
    for (final MiniGame game in kMiniGames) {
      final String? clip = Narration.clipFor(game.id);
      expect(clip, isNotNull, reason: 'لعبة من غير تسجيل: ${game.id}');
      expect(
        clip,
        'assets/audio/explain_${game.id}.wav',
        reason: 'اسم الملف لازم يكون نفس الآي دي: ${game.id}',
      );

      final String? script = MinigamesStrings.voiceScripts[game.id];
      expect(script, isNotNull, reason: 'لعبة من غير سكربت: ${game.id}');
      final int words = script!.trim().split(RegExp(r'\s+')).length;
      expect(
        words,
        inInclusiveRange(15, 30),
        reason: '${game.id}: $words كلمة، والمطلوب جملتين تلاتة قصيرة',
      );
    }
  });

  test('التسجيل الصح للعبة الصح', () {
    expect(Narration.clipFor('buzz'), 'assets/audio/explain_buzz.wav');
    expect(Narration.clipFor('mara'), 'assets/audio/explain_mara.wav');
    expect(Narration.clipFor('chain'), 'assets/audio/explain_chain.wav');
    expect(Narration.clipFor('nope'), isNull);

    // No two games share a file, so one game's explanation cannot be played
    // over another's pictures.
    expect(
      Narration.clips.values.toSet().length,
      Narration.clips.length,
      reason: 'ملف واحد مستخدم لأكتر من لعبة',
    );
    // The eight games are all in the map. The map carries the two modes too, so
    // this asks for them by name rather than comparing the whole key set.
    expect(
      Narration.clips.keys.toSet(),
      containsAll(kMiniGames.map((MiniGame g) => g.id)),
      reason: 'لعبة في القائمة من غير تسجيل',
    );
    for (final MiniGame game in kMiniGames) {
      expect(introBeatsFor(game.id), isNotEmpty, reason: 'مفيش مشاهد للعبة: ${game.id}');
      expect(kMiniIdentities.containsKey(game.id), isTrue, reason: 'مفيش هوية: ${game.id}');
    }
  });

  testWidgets('الكتم بيمنع التسجيل من إنه يشتغل أصلاً', (WidgetTester tester) async {
    Narration.isMuted = () => true;
    final _FakeNarrator fake = _FakeNarrator();
    Narration.newNarrator = () => fake;

    await tester.pumpWidget(frame(_intro('buzz', narrate: true)));
    await tester.pump();

    expect(fake.started, isEmpty, reason: 'التطبيق مكتوم والتسجيل اشتغل');
  });

  testWidgets('طول الشرح هو طول التسجيل، مش طول المشاهد', (WidgetTester tester) async {
    final _FakeNarrator fake = _FakeNarrator(length: const Duration(seconds: 20));
    Narration.newNarrator = () => fake;

    await tester.pumpWidget(frame(_intro('buzz', narrate: true)));
    await tester.pump();
    await tester.pump();

    expect(fake.started, <String>['assets/audio/explain_buzz.wav']);
    expect(find.text(MinigamesStrings.buzzIntroOne), findsOneWidget);

    // Twenty seconds over four beats is five seconds a beat: the first picture
    // is still the one on screen a second before the clip would move on, and the
    // second one is there after it.
    await tester.pump(const Duration(seconds: 4));
    expect(find.text(MinigamesStrings.buzzIntroOne), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text(MinigamesStrings.buzzIntroTwo), findsOneWidget);
  });

  testWidgets('التخطي بيوقف الصوت', (WidgetTester tester) async {
    final _FakeNarrator fake = _FakeNarrator();
    Narration.newNarrator = () => fake;
    bool done = false;

    await tester.pumpWidget(
      frame(
        MiniIntro(
          identity: kMiniIdentities['buzz']!,
          beats: introBeatsFor('buzz'),
          narrate: true,
          onDone: () => done = true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(fake.stopped, 0);

    await tester.tap(find.byType(MiniIntro));
    await tester.pump();

    expect(done, isTrue);
    expect(fake.stopped, greaterThan(0), reason: 'الشرح اتقفل والصوت لسه شغال');
  });

  testWidgets('الانترو اللي بيفتح اللعبة صامت', (WidgetTester tester) async {
    final _FakeNarrator fake = _FakeNarrator();
    Narration.newNarrator = () => fake;

    await tester.pumpWidget(frame(_intro('buzz', narrate: false)));
    await tester.pump();

    expect(fake.started, isEmpty, reason: 'التسجيل اشتغل في الانترو التلقائي');
    expect(MiniSound.didFire(MiniCue.buzzPress), isTrue);
  });

  testWidgets('زر الشرح في القائمة بيفتح الشرح من غير ما يدخل اللعبة', (WidgetTester tester) async {
    final _FakeNarrator fake = _FakeNarrator();
    Narration.newNarrator = () => fake;

    await tester.pumpWidget(frame(const MiniGamesRoot()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MiniIntro), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, MinigamesStrings.introReplay).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(MiniIntro), findsOneWidget);
    expect(fake.started, isNotEmpty, reason: 'الشرح فتح من غير صوت');
    expect(find.byType(RoadScreen), findsNothing, reason: 'الشرح فتح اللعبة نفسها');
  });

  testWidgets('تقليل الحركة من غير صوت بيخلص الشرح فوراً', (WidgetTester tester) async {
    Narration.isMuted = () => true;
    bool done = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true, size: Size(400, 800)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: MiniIntro(
              identity: kMiniIdentities['buzz']!,
              beats: introBeatsFor('buzz'),
              narrate: true,
              onDone: () => done = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(done, isTrue, reason: 'مفيش حركة ومفيش صوت، فالشرح كان لازم يخلص');
  });
}

Widget _intro(String id, {required bool narrate}) {
  return MiniIntro(
    identity: kMiniIdentities[id]!,
    beats: introBeatsFor(id),
    narrate: narrate,
    onDone: () {},
  );
}

Widget frame(Widget child) {
  return MaterialApp(
    theme: AppTheme.dark(),
    debugShowCheckedModeBanner: false,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0B0A),
        body: SafeArea(child: child),
      ),
    ),
  );
}

/// A narrator that records what it was asked to do instead of making a sound.
class _FakeNarrator implements Narrator {
  _FakeNarrator({this.length = const Duration(seconds: 12)});

  /// What the clip claims to be long. Null is a clip that would not report a
  /// length, which is the case the silent fallback exists for.
  final Duration? length;

  final List<String> started = <String>[];
  int stopped = 0;

  @override
  Future<Duration?> start(String asset) async {
    started.add(asset);
    return length;
  }

  @override
  Future<void> stop() async {
    stopped++;
  }
}
