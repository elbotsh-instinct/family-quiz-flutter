import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_family_rows.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_sound.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_selection_flight.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'pinned_bank.dart';
import 'quiz_frame.dart';

/// The view switch, measured rather than described: how long it runs from the
/// press to the last chip landing, whether any chip backs off its destination
/// (a bounce), and where a card cut by the row edge leaves from.
void main() {
  late AppState state;

  setUpAll(() async {
    launchSound = const SilentLaunchSound();
    await loadTestFonts();
    await loadTestImages();
    state = await AppBootstrap.run(source: StringBankSource(pinnedBankJson(), label: 'pinned'));
  });

  Finder chips() =>
      find.descendant(of: find.byType(QuizSelectionFlight), matching: find.byType(DecoratedBox));

  testWidgets('the switch is one ~200 ms gesture from the press to the last chip', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();

    // A fresh board pre-selects seven categories, so this is the widest wave
    // the screen can throw: the count that used to stretch the gesture.
    await tester.tap(find.text('جدول'));

    int ms = 0;
    while (chips().evaluate().isEmpty && ms < 300) {
      await tester.pump(const Duration(milliseconds: 1));
      ms += 1;
    }
    final int left = ms;
    expect(left, lessThan(300), reason: 'the flight never started');

    while (chips().evaluate().isNotEmpty && ms < 2000) {
      await tester.pump(const Duration(milliseconds: 1));
      ms += 1;
    }

    debugPrint('SWITCH TIMING: chips leave $left ms after the press, last one lands at $ms ms');
    expect(ms - left, lessThanOrEqualTo(205), reason: 'the budget is 200 ms of flight');
    expect(ms, lessThanOrEqualTo(240), reason: 'press to landed stays around 200 ms');
  }, tags: 'golden');

  testWidgets('no chip bounces: every one closes on its tile and never backs off', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text('جدول'));

    int ms = 0;
    while (chips().evaluate().isEmpty && ms < 300) {
      await tester.pump(const Duration(milliseconds: 1));
      ms += 1;
    }

    final List<List<Rect>> samples = <List<Rect>>[];
    while (chips().evaluate().isNotEmpty && ms < 1000) {
      samples.add(<Rect>[
        for (int i = 0; i < chips().evaluate().length; i++) tester.getRect(chips().at(i)),
      ]);
      await tester.pump(const Duration(milliseconds: 4));
      ms += 4;
    }
    expect(samples.length, greaterThan(10), reason: 'the flight has to be sampled mid-air');

    final List<Rect> landed = samples.last;
    double distance(Rect a, Rect b) => (a.center - b.center).distance;

    for (int chip = 0; chip < landed.length; chip++) {
      double previous = distance(samples.first[chip], landed[chip]);
      for (final List<Rect> sample in samples.skip(1)) {
        final double now = distance(sample[chip], landed[chip]);
        expect(
          now,
          lessThanOrEqualTo(previous + 0.75),
          reason:
              'chip $chip moved away from its tile between samples '
              '($previous -> $now): that is a bounce',
        );
        previous = now;
      }
      expect(previous, lessThan(1.0), reason: 'chip $chip never reached its tile');
    }
  }, tags: 'golden');

  testWidgets('a card cut by the row edge leaves from where it is, not from the screen edge', (
    WidgetTester tester,
  ) async {
    // Tall enough that the last family row clears the fixed start bar, since
    // that row is the one holding the unpicked cards on a fresh board.
    const Size phone = Size(360, 1000);
    await useViewport(tester, phone);
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();

    bool cut(Rect r) =>
        (r.left < -0.5 && r.right > 0.5) ||
        (r.left < phone.width - 0.5 && r.right > phone.width + 0.5);

    // Rows scroll sideways. Pick a card that is fully on screen and not picked
    // yet, then scroll its row until the edge cuts it: the state a family
    // reaches by scrolling sideways to see the rest of a family.
    Finder? cardFinder;
    Finder? list;
    // Any row whose cards are clear of the fixed start bar, so a drag reaches
    // them; a fresh board has seven of the nine categories picked already.
    for (int r = 0; r < find.byType(QuizFamilyRow).evaluate().length && cardFinder == null; r++) {
      final Finder row = find.byType(QuizFamilyRow).at(r);
      final Finder cards = find.descendant(of: row, matching: find.byType(QuizCategoryCard));
      final List<QuizCategoryCard> widgets = tester.widgetList<QuizCategoryCard>(cards).toList();
      for (int i = 0; i < widgets.length; i++) {
        final Rect rect = tester.getRect(cards.at(i));
        final bool onScreen = rect.left >= 0 && rect.right <= phone.width;
        final bool reachable = rect.center.dy < phone.height - 140;
        // Playable, because a category with no questions in the chosen rows
        // cannot be picked at all: tapping it changes nothing, so the card this
        // test follows never joins the flight and the chip it measures belongs
        // to another card. That is what «صور وكلمة» did in the pinned bank -
        // one row up, 171 px away. Picked or not is not a condition here: an
        // unpicked card is tapped below, a picked one already flies.
        if (widgets[i].playable && onScreen && reachable) {
          cardFinder = cards.at(i);
          list = find.descendant(of: row, matching: find.byType(ListView));
          break;
        }
      }
    }
    expect(cardFinder, isNotNull, reason: 'a row has to show a playable card to scroll');
    final Finder cardAt = cardFinder!;
    final Finder rowList = list!;
    // A fresh board has most categories picked already, so the card may well
    // fly without a tap. Tapping it then would unpick it and it would leave the
    // wave this test is measuring.
    if (!tester.widget<QuizCategoryCard>(cardAt).selected) {
      await tester.tap(cardAt);
      await tester.pumpAndSettle();
    }
    expect(
      tester.widget<QuizCategoryCard>(cardAt).selected,
      isTrue,
      reason: 'the card this test follows has to be one of the flying ones',
    );

    Future<bool> scrollUntilCut(double dx) async {
      for (int step = 0; step < 16; step++) {
        final Rect before = tester.getRect(cardAt);
        if (cut(before)) {
          return true;
        }
        await tester.drag(rowList, Offset(dx, 0));
        await tester.pumpAndSettle();
        if (tester.getRect(cardAt) == before) {
          return false;
        }
      }
      return cut(tester.getRect(cardAt));
    }

    debugPrint('EDGE START: ${tester.getRect(cardAt)}');
    if (!await scrollUntilCut(-40)) {
      await scrollUntilCut(40);
    }

    final Rect card = tester.getRect(cardAt);
    debugPrint('EDGE CUT: card $card, screen ${phone.width} wide');
    expect(cut(card), isTrue, reason: 'the card has to end up cut by the edge (it sits at $card)');

    // How many chips the switch owes: one per selected category, counted in the
    // view that is about to leave. A chip per selection is the promise; the
    // card followed above is only one of them.
    final int selectedCount = tester
        .widgetList<QuizCategoryCard>(find.byType(QuizCategoryCard))
        .where((QuizCategoryCard card) => card.selected)
        .length;
    expect(selectedCount, greaterThan(1), reason: 'the wave has to be worth measuring');

    await tester.tap(find.text('جدول'));
    int ms = 0;
    while (chips().evaluate().isEmpty && ms < 200) {
      await tester.pump(const Duration(milliseconds: 1));
      ms += 1;
    }
    expect(chips().evaluate(), isNotEmpty, reason: 'the flight has to start');
    expect(
      chips().evaluate().length,
      selectedCount,
      reason: 'a chip leaves for every selected category',
    );

    final List<Rect> leaving = <Rect>[
      for (int i = 0; i < chips().evaluate().length; i++) tester.getRect(chips().at(i)),
    ];
    Rect nearest = leaving.first;
    for (final Rect rect in leaving) {
      if ((rect.center - card.center).distance < (nearest.center - card.center).distance) {
        nearest = rect;
      }
    }
    debugPrint('CUT CARD: chip starts $nearest');
    expect(
      (nearest.center - card.center).distance,
      lessThan(1.0),
      reason: 'the chip starts where the cut card actually is',
    );
    expect(
      nearest.left < 0 || nearest.right > phone.width,
      isTrue,
      reason:
          'part of the chip starts outside the screen, so it slides in from the cut '
          'instead of appearing at the edge',
    );
  }, tags: 'golden');
}
