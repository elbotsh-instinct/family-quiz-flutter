import 'package:family_quiz/core/audio/narration.dart';
import 'package:family_quiz/core/settings/settings_controller.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/widgets/mode_explain_page.dart';
import 'package:family_quiz/features/home/widgets/mode_band.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/quiz/quiz_frame.dart';
import '../../support/test_harness.dart' show stubAudioPlugin;

/// The mode explainer: the recording sets the pace, the words are on screen, and
/// it opens from the mode's card before the mode does.
void main() {
  setUpAll(stubAudioPlugin);

  setUp(() {
    Narration.newNarrator = AudioNarrator.new;
    Narration.isMuted = () => SettingsController.instance.value.muted;
  });

  testWidgets('pause holds the caption and replay returns to the first beat', (
    WidgetTester tester,
  ) async {
    Narration.isMuted = () => true;
    await tester.pumpWidget(page());
    await tester.pump();
    await tester.tap(find.byTooltip('وقّف الشرح'));
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('جملة واحدة.'), findsOneWidget);
    await tester.tap(find.byTooltip('كمّل الشرح'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('جملة تانية.'), findsOneWidget);
    await tester.tap(find.byTooltip('من الأول'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('جملة واحدة.'), findsOneWidget);
  });

  testWidgets('التسجيل هو اللي بيحدد طول الشرح', (WidgetTester tester) async {
    final _FakeNarrator fake = _FakeNarrator(length: const Duration(seconds: 12));
    Narration.newNarrator = () => fake;

    await tester.pumpWidget(page());
    await tester.pump();
    await tester.pump();

    expect(fake.started, <String>['assets/audio/explain_quiz.wav']);
    expect(find.text('جملة واحدة.'), findsOneWidget);

    // Twelve seconds over three sentences is four seconds a sentence.
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('جملة واحدة.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('جملة تانية.'), findsOneWidget);
  });

  testWidgets('الكتم بيمنع الصوت، والكلام بيفضل بيتقري', (WidgetTester tester) async {
    Narration.isMuted = () => true;
    final _FakeNarrator fake = _FakeNarrator();
    Narration.newNarrator = () => fake;

    await tester.pumpWidget(page());
    await tester.pump();
    await tester.pump();

    expect(fake.started, isEmpty, reason: 'التطبيق مكتوم والتسجيل اشتغل');
    // The muted pace is five seconds a sentence: slower than the recordings, so
    // the words are readable rather than gone.
    expect(find.text('جملة واحدة.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('جملة تانية.'), findsOneWidget);
  });

  testWidgets('الدوس بيقفل الشرح ويوقف الصوت', (WidgetTester tester) async {
    final _FakeNarrator fake = _FakeNarrator();
    Narration.newNarrator = () => fake;
    bool done = false;

    await tester.pumpWidget(page(onDone: () => done = true));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byType(ModeExplainPage));
    await tester.pump();

    expect(done, isTrue);
    expect(fake.stopped, greaterThan(0));
  });

  testWidgets('كارت الطور بيفتح الشرح قبل الدخول للطور', (WidgetTester tester) async {
    final _FakeNarrator fake = _FakeNarrator();
    Narration.newNarrator = () => fake;
    bool entered = false;

    // The band does not own the explainer: the screen does, because the page
    // needs the app's context, not the band's. This test wires the same call the
    // home screen wires.
    const QuizMode mode = QuizMode();
    await tester.pumpWidget(
      quizFrame(
        ModeBand(
          mode: mode,
          onTap: (BuildContext card) => entered = true,
          onExplain: () => showModeExplain(
            tester.element(find.byType(ModeBand)),
            clipId: mode.explainerClip!,
            title: mode.title,
            script: mode.explainerScript ?? '',
            accent: mode.accent.color,
            stage: mode.explainerStage,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.bySemanticsLabel('إيه ده؟'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.info_outline_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(ModeExplainPage), findsOneWidget);
    expect(fake.started, isNotEmpty, reason: 'الشرح فتح من غير صوت');
    expect(entered, isFalse, reason: 'الشرح دخل الطور نفسه');
  });
}

Widget page({VoidCallback? onDone}) {
  return MaterialApp(
    theme: AppTheme.dark(),
    home: ModeExplainPage(
      clipId: 'quiz',
      title: 'كويز العيلة',
      script: 'جملة واحدة. جملة تانية. جملة تالتة.',
      accent: const Color(0xFFC8A24A),
      onDone: onDone,
    ),
  );
}

/// A narrator that records what it was asked to do instead of making a sound.
class _FakeNarrator implements Narrator {
  _FakeNarrator({this.length = const Duration(seconds: 12)});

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
