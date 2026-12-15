import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/home/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// The wiring: a family that has never picked gets the picker once, a family
/// that has picked never sees it again, and the choice is in the seat.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  // Outside the fake-async zone testWidgets builds: a decode started inside it
  // never completes, which would leave the picker spinning forever.
  setUp(() async {
    await CharacterAtlasCache.instance.preload(CharacterId.values);
  });

  testWidgets('a family that has never picked gets the picker on launch', (
    WidgetTester tester,
  ) async {
    final MemorySeatStore store = MemorySeatStore();
    await pumpPhoneApp(tester, state, seatStore: store);

    expect(find.byType(CharacterScreen), findsOneWidget, reason: 'first launch must ask');
    expect(find.text('الحركة'), findsNothing, reason: 'the picker is player-facing');
  });

  testWidgets('picking writes the seat and the home entry shows the name', (
    WidgetTester tester,
  ) async {
    final MemorySeatStore store = MemorySeatStore();
    await pumpPhoneApp(tester, state, seatStore: store);

    await tester.enterText(find.byType(TextField), 'سارة');
    await tester.pumpAndSettle();
    await tester.tap(find.text(CharacterId.playerRust.label));
    await tester.pumpAndSettle();

    expect(store.seats[AppRoutes.familySeat]?.id, CharacterId.playerRust);
    expect(store.seats[AppRoutes.familySeat]?.name, 'سارة');

    // Back to the board, through the same back control every mode has.
    await tester.tap(find.bySemanticsLabel(AppStrings.back));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('أنت: سارة'), findsOneWidget);
    expect(find.text('كويز العيلة'), findsOneWidget, reason: 'the board is still the board');
  });

  testWidgets('a family that has picked goes straight to the board', (WidgetTester tester) async {
    final MemorySeatStore store = MemorySeatStore();
    await store.write(AppRoutes.familySeat, const SeatCharacter(id: CharacterId.hijab));

    await pumpPhoneApp(tester, state, seatStore: store);

    expect(find.byType(CharacterScreen), findsNothing, reason: 'no picker on a later launch');
    expect(find.text('اكتب اسمك'), findsOneWidget);
  });

  testWidgets('the unnamed seat entry opens the picker any time', (WidgetTester tester) async {
    final MemorySeatStore store = MemorySeatStore();
    await store.write(AppRoutes.familySeat, const SeatCharacter(id: CharacterId.girl));

    await pumpPhoneApp(tester, state, seatStore: store);
    await tester.tap(find.text('اكتب اسمك'));
    await tester.pumpAndSettle();

    expect(find.byType(CharacterScreen), findsOneWidget);
  });

  testWidgets('a seat that cannot be read does not stop the board', (WidgetTester tester) async {
    await pumpPhoneApp(tester, state, seatStore: _BrokenSeatStore());

    expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);
    expect(find.text('كويز العيلة'), findsOneWidget);
    expect(find.text('مش قادرين نقرا اسمك · دوس تكتبه من الأول'), findsOneWidget);
    expect(find.byType(CharacterScreen), findsNothing, reason: 'no picker over a broken seat');
  });

  testWidgets('the debug lab writes its own seat, never the family seat', (
    WidgetTester tester,
  ) async {
    final MemorySeatStore store = MemorySeatStore();
    await store.write(AppRoutes.familySeat, const SeatCharacter(id: CharacterId.girl));
    await pumpPhoneApp(tester, state, seatStore: store);

    await tester.tap(find.bySemanticsLabel(AppStrings.settings));
    await tester.pumpAndSettle();
    // The lab link is debug-only, and tests run in debug.
    await tester.tap(find.text('مختبر الشخصيات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(CharacterId.man.label));
    await tester.pumpAndSettle();

    expect(
      store.seats[AppRoutes.familySeat]?.id,
      CharacterId.girl,
      reason: 'family seat untouched',
    );
    expect(store.seats[99]?.id, CharacterId.man, reason: 'the lab kept its own');
  });
}

/// A store that fails the way a corrupt file would.
class _BrokenSeatStore implements SeatStore {
  @override
  Future<SeatCharacter?> read(int seat) async {
    throw const SeatCharacterFormatException('seats.json is not an object');
  }

  @override
  Future<void> write(int seat, SeatCharacter? character) async {}
}
