import 'dart:convert';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/characters/widgets/character_sprite.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Tall phone viewport: the screen scrolls, and a chip below the fold cannot be
/// tapped in the default 800x600 test surface.
Future<void> _pumpScreen(
  WidgetTester tester, {
  bool devTools = true,
  SeatStore? store,
  int seat = 0,
}) async {
  tester.view.physicalSize = const Size(824, 3000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _host(
      // The key is the seat: pumping a different seat must build a new State,
      // because the seat is read once when the screen opens.
      CharacterScreen(
        key: ValueKey<int>(seat),
        devTools: devTools,
        seat: seat,
        seatStore: store ?? MemorySeatStore(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _host(Widget child) {
  return MaterialApp(
    theme: AppTheme.dark(),
    locale: const Locale('ar', 'EG'),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('the player-facing screen has no pose list', (WidgetTester tester) async {
    await _pumpScreen(tester, devTools: false);

    expect(find.text('الحركة'), findsNothing);
    expect(find.text('الصف كله على أرضية واحدة'), findsNothing);
    // What a player does see: the six, the host, one preview, his own body and
    // the name field.
    expect(find.text('اللاعبين'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'أنت'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(CharacterSprite), findsWidgets);
  });

  testWidgets('the pose list runs in cell order', (WidgetTester tester) async {
    await _pumpScreen(tester);

    // Each chip reads "<name> · <cell>". In RTL the first chip sits furthest
    // right and the wrap moves to the next row downwards, so reading order is
    // row by row, each row right to left.
    final List<(double, double, int)> chips = <(double, double, int)>[];
    for (final CharacterBeat beat in CharacterBeat.values) {
      final Finder chip = find.text('${beat.label} · ${cellOf(beat)}');
      expect(chip, findsOneWidget, reason: 'no chip reads "${beat.label} · ${cellOf(beat)}"');
      final Offset at = tester.getCenter(chip);
      chips.add((at.dy, -at.dx, cellOf(beat)));
    }
    chips.sort(((double, double, int) a, (double, double, int) b) {
      final int byRow = a.$1.compareTo(b.$1);
      return byRow != 0 ? byRow : a.$2.compareTo(b.$2);
    });
    expect(chips.map(((double, double, int) chip) => chip.$3).toList(), <int>[
      0,
      1,
      2,
      3,
      4,
      5,
    ], reason: 'the pose list is not in cell order');
  });

  testWidgets('the six stand in the order the player chips list them', (WidgetTester tester) async {
    await _pumpScreen(tester);

    // What the player reads in the chips, right to left, row by row.
    final List<(double, double, CharacterId)> chipOrder =
        <(double, double, CharacterId)>[
          for (final CharacterId id in CharacterId.cast)
            (
              tester.getCenter(find.widgetWithText(ChoiceChip, id.label)).dy,
              -tester.getCenter(find.widgetWithText(ChoiceChip, id.label)).dx,
              id,
            ),
        ]..sort(((double, double, CharacterId) a, (double, double, CharacterId) b) {
          final int byRow = a.$1.compareTo(b.$1);
          return byRow != 0 ? byRow : a.$2.compareTo(b.$2);
        });

    // What the row of six draws, right to left.
    final Finder row = find.byType(CharacterRow).first;
    expect(find.byType(CharacterRow), findsNWidgets(2));
    final List<(double, CharacterId)> drawn = <(double, CharacterId)>[
      for (final Element element
          in find.descendant(of: row, matching: find.byType(CharacterSprite)).evaluate())
        (
          -tester.getCenter(find.byWidget(element.widget)).dx,
          (element.widget as CharacterSprite).id,
        ),
    ]..sort(((double, CharacterId) a, (double, CharacterId) b) => a.$1.compareTo(b.$1));

    expect(
      drawn.map(((double, CharacterId) sprite) => sprite.$2).toList(),
      chipOrder.map(((double, double, CharacterId) chip) => chip.$3).toList(),
      reason: 'the row of six does not follow the player chips',
    );
  });

  testWidgets('a typed name becomes the player, and no caption promises a host', (
    WidgetTester tester,
  ) async {
    await _pumpScreen(tester, devTools: false);

    await tester.enterText(find.byType(TextField), '  عبد الرحمن ');
    await tester.pumpAndSettle();

    // The caption under the figure carries the name; the title never repeats it.
    expect(find.text('عبد الرحمن'), findsOneWidget);
    expect(find.text('اختار شخصيتك'), findsOneWidget);
    // This used to assert «المذيع هينادي عليك: <name>» was on screen. It was
    // removed on purpose: nothing in the game says the name. The quiz has no
    // host voice, `PlayerNames` has no caller, and the Millionaire host uses the
    // name typed on its own start screen. The guard is inverted rather than
    // deleted so the promise cannot come back without a host behind it.
    expect(find.textContaining('المذيع هينادي عليك'), findsNothing);
  });

  // Decode outside the fake-async test zone: real asset I/O never completes
  // inside testWidgets, which would leave the loading state spinning. Per test,
  // because the tear-down below clears the cache between tests.
  setUp(() async {
    await CharacterAtlasCache.instance.preload(CharacterId.values);
  });

  tearDown(CharacterAtlasCache.instance.clear);

  testWidgets('opens on the waiting beat with the atlas already decoded', (
    WidgetTester tester,
  ) async {
    await _pumpScreen(tester);

    // Preloaded at entry, so the first painted beat never pays the decode.
    expect(CharacterAtlasCache.instance.atlasOf(CharacterId.youngMan), isNotNull);
    // The screen opens on the player: the figure on screen is the one the
    // colours and the name field change.
    expect(find.widgetWithText(ChoiceChip, 'أنت'), findsOneWidget);
    expect(find.text('اختار شخصيتك'), findsOneWidget);
    expect(find.text('player_ivory · الانتظار'), findsOneWidget);
    expect(
      tester.widget<CharacterSprite>(find.byType(CharacterSprite).first).id,
      CharacterId.playerIvory,
    );
    expect(find.byType(CharacterSprite), findsWidgets);
  });

  testWidgets('a beat tap changes the beat the screen reports', (WidgetTester tester) async {
    await _pumpScreen(tester);

    await tester.tap(find.text('الفوز · 3'));
    await tester.pumpAndSettle();

    expect(find.text('player_ivory · الفوز'), findsOneWidget);
  });

  testWidgets('the host is offered as himself, not as a seventh player', (
    WidgetTester tester,
  ) async {
    await _pumpScreen(tester);

    expect(find.text('اللاعبين'), findsOneWidget);
    expect(find.text('المذيع'), findsWidgets);
    for (final CharacterId id in CharacterId.cast) {
      expect(find.text(id.label), findsWidgets, reason: '${id.wire} is not offered');
    }

    await tester.tap(find.text('المذيع').last);
    await tester.pumpAndSettle();

    // His cells mean something different, and the screen says so.
    expect(find.text('host · ترحيب'), findsOneWidget);
    expect(find.text('تقديم السؤال · 1'), findsOneWidget);
    expect(find.text('إعلان الإجابة · 3'), findsOneWidget);
  });

  testWidgets('a row of characters stands on one floor line', (WidgetTester tester) async {
    await _pumpScreen(tester);

    final Finder rowSprites = find.descendant(
      of: find.byType(CharacterRow).first,
      matching: find.byType(CharacterSprite),
    );
    final List<Rect> boxes = tester
        .widgetList<CharacterSprite>(rowSprites)
        .map((CharacterSprite sprite) => tester.getRect(find.byWidget(sprite)))
        .toList();
    expect(boxes.length, CharacterId.cast.length);
    final Set<double> bottoms = boxes.map((Rect box) => box.bottom).toSet();
    expect(bottoms.length, 1, reason: 'feet must share a baseline, got $bottoms');
  });

  testWidgets('the player has three bodies and ivory is the one he starts in', (
    WidgetTester tester,
  ) async {
    await _pumpScreen(tester);

    expect(CharacterId.playerBodies, <CharacterId>[
      CharacterId.playerIvory,
      CharacterId.playerRust,
      CharacterId.playerSlate,
    ]);
    expect(CharacterId.defaultPlayerBody, CharacterId.playerIvory);
    // Charcoal was built and rejected: its tee and trousers merge. It must not
    // exist as an id at all, so it cannot be wired by accident.
    expect(CharacterId.fromWire('player_charcoal'), isNull);
    expect(CharacterId.values.map((CharacterId id) => id.wire), isNot(contains('player_charcoal')));

    for (final CharacterId body in CharacterId.playerBodies) {
      expect(find.text(body.label), findsWidgets, reason: '${body.wire} is not offered');
      expect(
        CharacterAtlasCache.instance.atlasOf(body),
        isNotNull,
        reason: '${body.wire} not decoded',
      );
    }
  });

  testWidgets('picking a colour changes the body that is drawn', (WidgetTester tester) async {
    await _pumpScreen(tester);

    final Finder preview = find.byType(CharacterSprite).first;
    expect(tester.widget<CharacterSprite>(preview).id, CharacterId.playerIvory);

    await tester.tap(find.text(CharacterId.playerRust.label));
    await tester.pumpAndSettle();

    expect(tester.widget<CharacterSprite>(preview).id, CharacterId.playerRust);
    expect(tester.widget<CharacterSprite>(preview).beat, CharacterBeat.waiting);
  });

  testWidgets('the name is written under the figure, and only there', (
    WidgetTester tester,
  ) async {
    await _pumpScreen(tester);

    await tester.tap(find.text(CharacterId.playerSlate.label));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  عبد   الرحمن ');
    await tester.pumpAndSettle();

    // Header and the caption under the figure. The host's line that used to be
    // asserted here is gone with the promise behind it: see the note in the
    // test above.
    expect(find.text('عبد الرحمن'), findsOneWidget);
    expect(find.text('اختار شخصيتك'), findsOneWidget);
    expect(find.textContaining('هينادي'), findsNothing);
    expect(
      tester.widget<CharacterSprite>(find.byType(CharacterSprite).first).id,
      CharacterId.playerSlate,
    );
  });

  testWidgets('the colour row belongs to «أنت» and keeps its space', (WidgetTester tester) async {
    await _pumpScreen(tester);

    double rowTop() => tester.getRect(find.byType(TextField)).top;
    double headingTop() => tester.getRect(find.text('اكتب اسمك واختار لون القميص')).top;

    // Open on the player: the colours are there and they change what is drawn.
    expect(find.text(CharacterId.playerRust.label), findsOneWidget);
    final double openRow = rowTop();
    final double openHeading = headingTop();

    await tester.tap(find.text(CharacterId.girl.label));
    await tester.pumpAndSettle();

    // A family member has no colour to pick, so the control is hidden and
    // cannot be tapped (it stays in the tree only to hold its space).
    expect(find.text(CharacterId.playerRust.label).hitTestable(), findsNothing);
    // ...but nothing moved: the space it took is still reserved.
    expect(rowTop(), openRow, reason: 'the screen jumped when the colours were hidden');
    expect(headingTop(), openHeading);

    await tester.tap(find.widgetWithText(ChoiceChip, 'أنت'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CharacterSprite>(find.byType(CharacterSprite).first).id,
      CharacterId.playerIvory,
    );
    expect(find.text(CharacterId.playerRust.label).hitTestable(), findsOneWidget);
  });

  testWidgets('the title is a screen heading, never the selection', (WidgetTester tester) async {
    await _pumpScreen(tester);

    // Nothing is captioned under the figure until there is a name, so the only
    // words above it are the heading.
    expect(find.text('اختار شخصيتك'), findsOneWidget);
    // The chip and the section heading, and nothing under the figure.
    expect(find.text('أنت'), findsNWidgets(2));

    await tester.tap(find.text(CharacterId.girl.label));
    await tester.pumpAndSettle();
    expect(find.text('اختار شخصيتك'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'أنت'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'سارة');
    await tester.pumpAndSettle();

    expect(
      find.text('اختار شخصيتك'),
      findsOneWidget,
      reason: 'the heading must not become the name',
    );
    expect(
      find.text('سارة'),
      findsNWidgets(2),
      reason: 'the field itself, and the caption under the figure',
    );
  });

  testWidgets('the seat is written when a family member is picked', (WidgetTester tester) async {
    final MemorySeatStore store = MemorySeatStore();
    await _pumpScreen(tester, store: store);

    await tester.tap(find.text(CharacterId.man.label));
    await tester.pumpAndSettle();

    expect(store.seats[0]?.id, CharacterId.man);
    expect(store.seats[0]?.name, isNull, reason: 'a family member carries no name');
    expect(jsonEncode(store.seats[0]!.toJson()), '{"id":"man"}');
  });

  testWidgets('the seat is written when the player picks a colour and a name', (
    WidgetTester tester,
  ) async {
    final MemorySeatStore store = MemorySeatStore();
    await _pumpScreen(tester, store: store);

    await tester.tap(find.text(CharacterId.playerRust.label));
    await tester.pumpAndSettle();
    expect(store.seats[0]?.id, CharacterId.playerRust);

    await tester.enterText(find.byType(TextField), '  سارة  ');
    await tester.pumpAndSettle();

    expect(jsonEncode(store.seats[0]!.toJson()), '{"id":"player_rust","name":"سارة"}');
  });

  testWidgets('looking at the host does not touch the seat', (WidgetTester tester) async {
    final MemorySeatStore store = MemorySeatStore();
    await _pumpScreen(tester, store: store);

    await tester.tap(find.text(CharacterId.girl.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(CharacterId.host.label).last);
    await tester.pumpAndSettle();

    expect(store.seats[0]?.id, CharacterId.girl, reason: 'the host is not a contestant');
  });

  testWidgets('a stored choice comes back when the screen opens', (WidgetTester tester) async {
    final MemorySeatStore store = MemorySeatStore();
    await store.write(0, const SeatCharacter(id: CharacterId.playerSlate, name: 'عبد الرحمن'));
    await store.write(1, const SeatCharacter(id: CharacterId.hijab));

    await _pumpScreen(tester, store: store);
    expect(
      tester.widget<CharacterSprite>(find.byType(CharacterSprite).first).id,
      CharacterId.playerSlate,
    );
    expect(find.text('عبد الرحمن'), findsNWidgets(2), reason: 'the field and the caption');

    // A different seat reads its own choice, not seat 0's.
    await _pumpScreen(tester, store: store, seat: 1);
    expect(
      tester.widget<CharacterSprite>(find.byType(CharacterSprite).first).id,
      CharacterId.hijab,
    );
  });
}
