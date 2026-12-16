import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/referee/referee_figure.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The host is a painter now, not a cell of an atlas.
///
/// The two things a screen depends on are held here: his box is the shape the
/// old sprite occupied (so no layout moved when the drawing was replaced), and
/// a beat still reaches a reaction. The drawing itself is proved by frames, not
/// by this file.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the box keeps the cast cell ratio', () {
    expect(HostFigure.boxOf(200), const Size(100, 200));
    expect(HostFigure.boxOf(115), const Size(57.5, 115));
  });

  test('every beat maps to a reaction, and no beat is left out', () {
    for (final CharacterBeat beat in CharacterBeat.values) {
      expect(RefereeReaction.forBeat(beat), isA<RefereeReaction>());
    }
    // The two the game does not have a beat for are reachable by name.
    expect(RefereeReaction.celebrate.label, 'فوز');
    expect(RefereeReaction.defeat.label, 'خسارة');
  });

  testWidgets('the host paints into exactly the box a screen reserved', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: HostFigure(beat: CharacterBeat.waiting, height: 120, motion: false),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(HostFigure)), const Size(60, 120));
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('a pinned reaction paints without a ticker', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: HostFigure(
              beat: CharacterBeat.win,
              height: 240,
              motion: false,
              progress: 0.3,
            ),
          ),
        ),
      ),
    );
    // A still figure settles, which is the property the rest of the suite
    // depends on: no frame is scheduled after this one.
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  _beatPathHolds();
}

/// The beat-only path is the contract every screen already uses: a screen says
/// what the game is doing and nothing else. Another lane is building the two
/// mode explainers on it right now, so it is held here explicitly.
void _beatPathHolds() {
  testWidgets('a screen that passes only a beat gets a moving host', (WidgetTester tester) async {
    RefereeFigure.motionEnabled = true;
    addTearDown(() => RefereeFigure.motionEnabled = false);

    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(child: HostFigure(beat: CharacterBeat.waiting, height: 160)),
        ),
      ),
    );
    await tester.pump();
    // A breathing host keeps scheduling frames: that is the animation.
    expect(tester.binding.hasScheduledFrame, isTrue);

    // And a beat change plays a reaction rather than cutting.
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(child: HostFigure(beat: CharacterBeat.win, height: 160)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(tester.binding.hasScheduledFrame, isTrue);
  });
}
