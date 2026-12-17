import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class CountingStore implements SeatStore {
  final MemorySeatStore inner = MemorySeatStore();
  int writes = 0;

  @override
  Future<SeatCharacter?> read(int seat) => inner.read(seat);

  @override
  Future<void> write(int seat, SeatCharacter? character) {
    writes += 1;
    return inner.write(seat, character);
  }
}

/// The name field saves as it is typed and the store rewrites the whole seats
/// file on every write, so a write per keystroke is a file rewrite per letter on
/// the oldest phone in the family. One write per burst, carrying the last thing
/// typed rather than the first.
void main() {
  testWidgets('typing a name writes the seat once, with the whole name', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final CountingStore store = CountingStore();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: CharacterScreen(seatStore: store, initial: CharacterId.playerRust),
        ),
      ),
    );
    await tester.pump();

    final Finder field = find.byType(TextField).first;
    for (final String typed in <String>['س', 'سا', 'سار', 'سارة']) {
      await tester.enterText(field, typed);
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 400));

    expect(store.writes, 1, reason: 'one write for the burst, not one per letter');
    expect(store.inner.seats[0]?.name, 'سارة', reason: 'and it carries the last thing typed');
  });

  testWidgets('a name typed and then left behind is still saved', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final CountingStore store = CountingStore();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: CharacterScreen(seatStore: store, initial: CharacterId.playerRust),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'يوسف');
    await tester.pump(const Duration(milliseconds: 40));

    // Left before the debounce fired.
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox.shrink())));
    await tester.pump(const Duration(milliseconds: 10));

    expect(store.inner.seats[0]?.name, 'يوسف', reason: 'the choice survives leaving the screen');
  });
}
