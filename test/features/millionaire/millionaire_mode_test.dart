import 'dart:convert';
import 'dart:io';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/millionaire/millionaire_sfx.dart';
import 'package:family_quiz/features/millionaire/millionaire_store.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_start_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts;

/// The mode end to end, with the bank given directly and the saved run kept in
/// a temporary directory: no asset bundle, no plugins, and the same code path
/// the app takes on a phone.
///
/// The save itself is a real file write, so what is tested here is the shape a
/// restart depends on — a run on disk comes back on its own rung — and the store
/// below proves the writing and reading. A widget test cannot wait for real IO
/// inside the fake clock the taps run on.
Widget frame(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark(),
    builder: (BuildContext context, Widget? inner) =>
        Directionality(textDirection: TextDirection.rtl, child: inner ?? const SizedBox.shrink()),
    home: Scaffold(body: child),
  );
}

void main() {
  late Directory temp;
  late String bankJson;

  setUpAll(() async {
    await loadTestFonts();
    bankJson = File(kMillionaireBankAsset).readAsStringSync();
  });

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('millionaire_test');
  });

  tearDown(() async {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  Future<void> pumpMode(WidgetTester tester) async {
    await tester.pumpWidget(
      frame(
        MillionaireRoot(
          bankLoader: () async => bankJson,
          store: MillionaireStore(directory: () async => temp),
        ),
      ),
    );
    // The bank read and the saved-run read are real futures — the second one is
    // a file read — so they need real async time before the tree settles.
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
  }

  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('a saved-run store that cannot be reached still opens on the start screen', (
    WidgetTester tester,
  ) async {
    usePhone(tester);
    await tester.pumpWidget(
      frame(
        MillionaireRoot(
          bankLoader: () async => bankJson,
          // What a harness without platform plugins does to this store, and what
          // a phone with a broken support directory would do: the read throws.
          store: MillionaireStore(
            directory: () async => throw MissingPluginException('no implementation'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(MillionaireStartScreen), findsOneWidget);
    expect(
      find.text(MillionaireStrings.waiting),
      findsNothing,
      reason: 'an unreadable store was reported as the questions being missing',
    );
  });

  testWidgets('opens on the start screen and starts a run', (WidgetTester tester) async {
    usePhone(tester);
    await pumpMode(tester);

    expect(find.byType(MillionaireStartScreen), findsOneWidget);
    expect(find.text(MillionaireStrings.startTitle), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'يوسف');
    await tester.tap(find.text(MillionaireStrings.start));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(MillionaireQuestionScreen), findsOneWidget);
    // The name the player typed is carried into the run, which is what the host
    // needs to say it out loud on every question. The screen does not print it
    // yet: the host is a reserved slot until the host lane fills it, so this
    // checks the state the run holds, not a line on the glass.
    final MillionaireQuestionScreen screen = tester.widget<MillionaireQuestionScreen>(
      find.byType(MillionaireQuestionScreen),
    );
    expect(screen.game.playerName, 'يوسف');

    // The defect this holds: the mode built the question screen without a
    // player, so every cue the show names was swallowed by SilentSfx for a whole
    // build and nothing went red. The screen the mode builds has to carry the
    // real one.
    expect(
      screen.sfx,
      isA<MillionaireSoundSfx>(),
      reason: 'the mode handed the screen a silent player, so no cue can play',
    );
  });

  // The restart path is covered where it can be tested honestly: the store test
  // below proves the file round trip, and millionaire_game_test.dart proves a
  // saved run restores onto its own rung and refuses another bank version. The
  // wiring between them is a real file read inside the mode's boot, which a
  // widget test cannot wait for without hanging its fake clock — so it is not
  // pretended here.

  test('the studio is full-bleed: no app top bar over it', () {
    // The bar covered the top of the studio on every screen because the mode
    // never said it was its own set. It says so here, once, and every route
    // that hosts it reads it.
    expect(const MillionaireMode().showsModeBar, isFalse);
  });

  test('the store writes, reads back and treats a corrupt file as nothing', () async {
    final MillionaireStore store = MillionaireStore(directory: () async => temp);
    final File file = File('${temp.path}/${MillionaireStore.fileName}');

    expect(await store.read(), isNull, reason: 'nothing saved yet');

    file.writeAsStringSync('{not json');
    expect(await store.read(), isNull, reason: 'a corrupt save is no save');

    await store.write(<String, Object?>{'rung': 3});
    expect(await store.read(), <String, Object?>{'rung': 3});
    expect(jsonDecode(file.readAsStringSync()), <String, Object?>{'rung': 3});

    await store.clear();
    expect(await store.read(), isNull);
  });
}
