import 'package:family_quiz/core/audio/narration.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The explanation on arrival, and the two clocks it has to live with.
///
/// The clip is fourteen to twenty-one seconds and the arrival is two and a half,
/// so the only question worth a test is what happens in the seventeen seconds
/// where they overlap: the voice has to start on its own, the board has to be
/// finished and usable while it talks, and the talking has to be stoppable
/// without stopping the board.

/// A player that remembers what it was asked to do.
///
/// [playNow] is the fast path the arrival uses; [start] is the paced path that
/// waits for the length. [startedWithoutWaiting] is the number of times the
/// arrival took the first one, and [startWaits] records any call to the second:
/// an arrival that went through the length report would be a voice that starts
/// after the board.
class FakeNarrator implements ImmediateNarrator {
  FakeNarrator(this.length);

  final Duration? length;
  final List<String> started = <String>[];
  int stops = 0;
  int startedWithoutWaiting = 0;
  int startWaits = 0;

  @override
  Future<bool> playNow(String asset) async {
    started.add(asset);
    allStarts.add(asset);
    startedWithoutWaiting++;
    return length != null;
  }

  @override
  Future<Duration?> start(String asset) async {
    startWaits++;
    started.add(asset);
    allStarts.add(asset);
    return length;
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

FakeNarrator? lastNarrator;

/// Every clip any narrator was asked for, across the replacements.
final List<String> allStarts = <String>[];
Duration clipLength = const Duration(seconds: 20);

Widget stage({
  required Widget child,
  bool badge = false,
  bool visible = false,
  VoidCallback? onReplay,
}) {
  final Widget body = badge
      ? MiniIntroReplay(
          identity: kMiniIdentities['road']!,
          visible: visible,
          onReplay: onReplay ?? () {},
          child: child,
        )
      : child;
  return MaterialApp(
    home: MediaQuery(
      data: const MediaQueryData(size: Size(412, 915)),
      child: Scaffold(body: body),
    ),
  );
}

Widget entrance({required String gameId, bool enabled = true, VoidCallback? onDone}) {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: SizedBox(
      width: 412,
      height: 915,
      child: MiniEntrance(
        gameId: gameId,
        enabled: enabled,
        onDone: onDone,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < 4; i++)
              MiniEnterItem(
                index: i,
                child: SizedBox(height: 100, child: Text('$i')),
              ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    Narration.isMuted = () => false;
    lastNarrator = null;
    allStarts.clear();
    clipLength = const Duration(seconds: 20);
    Narration.newNarrator = () => lastNarrator = FakeNarrator(clipLength);
    await MiniNarration.stop();
  });

  tearDown(() async {
    await MiniNarration.stop();
    Narration.newNarrator = AudioNarrator.new;
    Narration.isMuted = () => false;
  });

  testWidgets('التعليق يشتغل لوحده أول ما اللوحة توصل، من غير أي لمسة', (WidgetTester tester) async {
    await tester.pumpWidget(stage(child: entrance(gameId: 'road')));
    await tester.pump();

    expect(lastNarrator, isNotNull, reason: 'ما اتعملش مشغل صوت خالص');
    expect(lastNarrator!.started, <String>['assets/audio/explain_road.wav']);
    expect(MiniNarration.speaking.value, isTrue);
  });

  testWidgets('الصوت بيبدأ في نفس فريم اللوحة، مش بعد ما الملف يقول طوله', (WidgetTester tester) async {
    await tester.pumpWidget(stage(child: entrance(gameId: 'road')));
    // One frame: the arrival has just started, and the voice is already going.
    await tester.pump();

    final MiniEntranceState state = tester.state<MiniEntranceState>(find.byType(MiniEntrance));
    expect(state.progress, 0.0, reason: 'الفريم الأول لسه ما اتحركش');
    expect(lastNarrator!.startedWithoutWaiting, 1);
    expect(
      lastNarrator!.startWaits,
      0,
      reason: 'الوصول استنى طول الملف قبل ما يشغل الصوت',
    );
    expect(allStarts, <String>['assets/audio/explain_road.wav']);
  });

  testWidgets('الوصول ما بقاش بوابة: اللوحة بتخلص في ٢.٥ ثانية والصوت لسه شغال', (WidgetTester tester) async {
    bool done = false;
    await tester.pumpWidget(stage(child: entrance(gameId: 'road', onDone: () => done = true)));
    await tester.pump();

    final MiniEntranceState state = tester.state<MiniEntranceState>(find.byType(MiniEntrance));

    await tester.pump(const Duration(milliseconds: 2400));
    expect(state.progress, 1.0, reason: 'اللوحة ما وصلتش في الوقت');
    expect(done, isTrue);

    // Twenty seconds of talking, and the board is already standing under it.
    await tester.pump(const Duration(seconds: 12));
    expect(MiniNarration.speaking.value, isTrue, reason: 'الصوت اتقطع بدري');
    expect(lastNarrator!.stops, 0, reason: 'حاجة وقفت الصوت من غير ما حد يطلب');
  });

  testWidgets('فيه زرار يسكت الشرح، ولسه اللوحة بتوصل بعده', (WidgetTester tester) async {
    await tester.pumpWidget(stage(
      badge: true,
      child: entrance(gameId: 'road'),
    ));
    await tester.pump();

    expect(find.byTooltip('اسكت الشرح'), findsOneWidget);

    await tester.tap(find.byTooltip('اسكت الشرح'));
    await tester.pump();

    expect(lastNarrator!.stops, 1);
    expect(MiniNarration.speaking.value, isFalse);
    expect(find.byTooltip('اسكت الشرح'), findsNothing);

    // The arrival was never the voice's to stop.
    final MiniEntranceState state = tester.state<MiniEntranceState>(find.byType(MiniEntrance));
    await tester.pump(const Duration(milliseconds: 2400));
    expect(state.progress, 1.0);
  });

  testWidgets('شوف الشرح بيعيد الحركة والصوت مع بعض', (WidgetTester tester) async {
    await tester.pumpWidget(stage(badge: true, visible: true, child: entrance(gameId: 'road')));
    await tester.pump();
    expect(allStarts.length, 1);

    // What the screens do on replay: drop the arrival, then bring it back.
    await tester.pumpWidget(stage(
      badge: true,
      visible: true,
      child: entrance(gameId: 'road', enabled: false),
    ));
    await tester.pump();
    await tester.pumpWidget(stage(badge: true, visible: true, child: entrance(gameId: 'road')));
    await tester.pump();

    expect(allStarts.length, 2, reason: 'الصوت ما اتعادش مع الحركة');
    expect(allStarts.last, 'assets/audio/explain_road.wav');
    expect(MiniNarration.speaking.value, isTrue);
  });

  testWidgets('لعبة من غير تسجيل: سكوت، ومن غير ما يتعمل مشغل', (WidgetTester tester) async {
    await tester.pumpWidget(stage(child: entrance(gameId: 'no_such_game')));
    await tester.pump();

    expect(lastNarrator, isNull);
    expect(MiniNarration.speaking.value, isFalse);

    final MiniEntranceState state = tester.state<MiniEntranceState>(find.byType(MiniEntrance));
    await tester.pump(const Duration(milliseconds: 2400));
    expect(state.progress, 1.0, reason: 'اللعبة اللي من غير صوت لازم توصل عادي');
  });

  test('المكتوم ما بيشغلش حاجة', () async {
    Narration.isMuted = () => true;
    await MiniNarration.play('road');
    expect(lastNarrator, isNull);
    expect(MiniNarration.speaking.value, isFalse);
  });

  test('التسجيلات السبعة كلها موجودة في الـbundle', () async {
    for (final String id in <String>['bus', 'road', 'tf', 'buzz', 'bid', 'who', 'chain']) {
      final String? asset = Narration.clipFor(id);
      expect(asset, isNotNull, reason: 'لعبة من غير مسار: $id');
      final ByteData data = await rootBundle.load(asset!);
      expect(data.lengthInBytes, greaterThan(100000), reason: '$id: الملف فاضي أو ناقص');
    }
  });
}
