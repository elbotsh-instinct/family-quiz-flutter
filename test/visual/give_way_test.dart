import 'package:family_quiz/features/minigames/widgets/give_way.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The rule itself, on synthetic blocks: which tier gives way, in what order,
/// that the level never steps back down, and that no level can throw.
void main() {
  late ValueNotifier<int> level;

  setUp(() => level = ValueNotifier<int>(0));
  tearDown(() => level.dispose());

  Widget harness({
    required double height,
    required double captionHeight,
    double contentHeight = 100,
    double absorbMin = 120,
    double gap = 12,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: height,
          child: MiniGiveWay(
            level: level,
            blocks: <MiniBlock>[
              const MiniBlock.gap(0),
              MiniBlock.gap(gap),
              MiniBlock.caption(
                child: SizedBox(height: captionHeight, child: const Text('caption')),
              ),
              MiniBlock.content(
                child: SizedBox(height: contentHeight, child: const Text('content')),
              ),
              MiniBlock.absorb(
                minHeight: absorbMin,
                child: const SizedBox.expand(child: Text('board')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('everything fits: level 0, nothing scrolls', (WidgetTester tester) async {
    await tester.pumpWidget(harness(height: 600, captionHeight: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(level.value, 0);
    final ScrollableState scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scrollable.position.maxScrollExtent, 0);
  });

  testWidgets('a little over: the decorative gap goes first, level 1', (WidgetTester tester) async {
    // 12 + 50 + 100 + 120 = 282 wanted, 272 given: 10 over. The gap is 12.
    await tester.pumpWidget(harness(height: 272, captionHeight: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(level.value, 1);
    final ScrollableState scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scrollable.position.maxScrollExtent, 0);
  });

  testWidgets('still over after the gap: the caption goes, level 3', (WidgetTester tester) async {
    // 12 + 50 + 100 + 120 = 282 wanted, 250 given: the gap is not enough, so the
    // caption is what gives way. Level 2 has nothing reserved on this screen.
    await tester.pumpWidget(harness(height: 250, captionHeight: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(level.value, 3);
    final ScrollableState scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scrollable.position.maxScrollExtent, 0);
  });

  testWidgets('nothing left to give: it scrolls, level 5, and still does not throw',
      (WidgetTester tester) async {
    // 100 content + 120 board floor = 220, and the viewport is 150.
    await tester.pumpWidget(harness(height: 150, captionHeight: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(level.value, 5);
    final ScrollableState scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('the level never steps back down', (WidgetTester tester) async {
    await tester.pumpWidget(harness(height: 250, captionHeight: 50));
    await tester.pumpAndSettle();
    expect(level.value, 3);
    // The same screen with room to spare: the caption does not come back.
    await tester.pumpWidget(harness(height: 900, captionHeight: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(level.value, 3);
  });


  testWidgets('a grow block keeps its measured height and the absorber takes the rest',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 300,
          child: MiniGiveWay(
            level: level,
            blocks: <MiniBlock>[
              const MiniBlock.gap(12),
              const MiniBlock.grow(child: SizedBox(height: 60, child: Text('rows'))),
              const MiniBlock.absorb(
                minHeight: 40,
                child: SizedBox.expand(child: Text('board')),
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(level.value, 0);
    expect(tester.getSize(find.text('rows')).height, 60);
    expect(tester.getSize(find.text('board')).height, 300 - 12 - 60);
  });

  testWidgets('a grow block never shrinks to make room', (WidgetTester tester) async {
    // 12 + 60 + 40 = 112 wanted and 80 given: the gap goes, then the caption
    // tier has nothing, and the absorber keeps its floor rather than the grow
    // block losing any of its measured height.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 80,
          child: MiniGiveWay(
            level: level,
            blocks: <MiniBlock>[
              const MiniBlock.gap(12),
              const MiniBlock.grow(child: SizedBox(height: 60, child: Text('rows'))),
              const MiniBlock.absorb(
                minHeight: 40,
                child: SizedBox.expand(child: Text('board')),
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(level.value, 5);
    expect(tester.getSize(find.text('rows')).height, 60);
  });


  testWidgets('furniture sits at its floor and takes what the absorber leaves',
      (WidgetTester tester) async {
    // 12 + 40 absorb floor (capped at 40) + 30 + 30 furniture floors = 112 in
    // 160: the absorber stops at its cap and the 48 above it goes to the two
    // furniture blocks rather than being left as a bare band.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 160,
          child: MiniGiveWay(
            level: level,
            blocks: <MiniBlock>[
              const MiniBlock.gap(12),
              const MiniBlock.absorb(
                minHeight: 40,
                maxHeight: 40,
                child: SizedBox.expand(child: Text('board')),
              ),
              const MiniBlock.furniture(floor: 30, child: SizedBox(height: 90, child: Text('row one'))),
              const MiniBlock.furniture(floor: 30, child: SizedBox(height: 90, child: Text('row two'))),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.text('board')).height, 40);
    expect(tester.getSize(find.text('row one')).height, 54);
    expect(tester.getSize(find.text('row two')).height, 54);
  });


  testWidgets('a measure reports the height its child needs, and never overflows the box',
      (WidgetTester tester) async {
    double reported = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 40,
          child: MiniMeasure(
            onHeight: (double h) => reported = h,
            child: const SizedBox(height: 120, child: Text('tall')),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(reported, 120);
    expect(tester.getSize(find.byType(MiniMeasure)).height, 40);
  });


  testWidgets('two absorbers share the leftover in order, each up to its cap',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 200,
          child: MiniGiveWay(
            level: level,
            blocks: <MiniBlock>[
              const MiniBlock.content(child: SizedBox(height: 40, child: Text('top'))),
              const MiniBlock.absorb(
                minHeight: 0,
                maxHeight: 20,
                child: SizedBox.expand(child: Text('first spare')),
              ),
              const MiniBlock.absorb(child: SizedBox.expand(child: Text('second spare'))),
              const MiniBlock.content(child: SizedBox(height: 40, child: Text('bottom'))),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // 200 - 40 - 40 = 120 of leftover: the capped absorber takes its 20 and the
    // open one takes the other 100.
    expect(tester.getSize(find.text('first spare')).height, 20);
    expect(tester.getSize(find.text('second spare')).height, 100);
    expect(tester.getSize(find.text('bottom')).height, 40);
  });

  testWidgets('a spare held in place keeps the blocks above and below where they were',
      (WidgetTester tester) async {
    double topY(WidgetTester t) => t.getTopLeft(find.text('bottom')).dy;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 300,
          child: MiniGiveWay(
            level: level,
            blocks: <MiniBlock>[
              const MiniBlock.content(child: SizedBox(height: 100, child: Text('top'))),
              const MiniBlock.absorb(child: SizedBox.shrink()),
              const MiniBlock.content(child: SizedBox(height: 60, child: Text('bottom'))),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The bottom block sits at the bottom of the column, not directly under the
    // top one: the spare is held between them.
    expect(topY(tester), 240);
    expect(tester.getSize(find.text('bottom')).height, 60);
  });

  testWidgets('the board takes the leftover, never less than its floor',
      (WidgetTester tester) async {
    await tester.pumpWidget(harness(height: 600, captionHeight: 50));
    await tester.pumpAndSettle();
    final Size board = tester.getSize(find.text('board'));
    expect(board.height, 600 - 12 - 50 - 100);
    await tester.pumpWidget(harness(height: 300, captionHeight: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final Size tight = tester.getSize(find.text('board'));
    expect(tight.height, greaterThanOrEqualTo(120));
  });
}
