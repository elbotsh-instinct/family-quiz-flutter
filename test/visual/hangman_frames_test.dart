@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/widgets/mode_host.dart';
import 'package:family_quiz/features/hangman/hangman_mode.dart';
import 'package:family_quiz/features/hangman/model/hangman_round.dart';
import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:family_quiz/features/hangman/screens/hangman_category_screen.dart';
import 'package:family_quiz/features/hangman/screens/hangman_handover_screen.dart';
import 'package:family_quiz/features/hangman/screens/hangman_menu_screen.dart';
import 'package:family_quiz/features/hangman/screens/hangman_round_screen.dart';
import 'package:family_quiz/features/hangman/screens/hangman_set_word_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// Writes حبل المشنقة's pages to PNGs, for a reader who cannot run the app.
///
/// 412x915 logical at ratio 2 - the same capture the goldens use - so each frame
/// is 824x1830. The mode is pumped inside the real shell (ModeHost, the app's
/// theme, Arabic and RTL at the root), so a frame is what the phone draws, not a
/// screen floating on a white background.
const String _out = 'build/hangman-frames';
const Key _shot = Key('hangman.frames');

Future<void> _write(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_out).createSync(recursive: true);
    File('$_out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

/// A mode whose only job is to hand the shell a page to draw.
class _PageMode extends HangmanMode {
  const _PageMode(this.page);

  final Widget page;

  @override
  Widget build(BuildContext context) => page;
}

void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  Widget shell(Widget page) {
    return AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        locale: const Locale('ar', 'EG'),
        supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (BuildContext context, Widget? child) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(key: _shot, child: child ?? const SizedBox.shrink()),
          );
        },
        home: ModeHost(mode: _PageMode(page)),
      ),
    );
  }

  Future<void> pump(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(shell(page));
    await tester.pump(const Duration(milliseconds: 700));
  }

  testWidgets('the menu', (WidgetTester tester) async {
    await pump(tester, HangmanMenuScreen(onTwoPlayers: () {}, onComputer: () {}));
    await _write(tester, '01_menu');
  });

  testWidgets('the setter types the word', (WidgetTester tester) async {
    await pump(tester, HangmanSetWordScreen(onWord: (_) {}, onBack: () {}));
    await tester.enterText(find.byType(TextField), 'ملوخية');
    await tester.pump(const Duration(milliseconds: 400));
    await _write(tester, '02_set_word');
  });

  testWidgets('the handover', (WidgetTester tester) async {
    await pump(tester, HangmanHandoverScreen(onStart: () {}, onBack: () {}));
    await _write(tester, '03_handover');
  });

  testWidgets('the category before the computer round', (WidgetTester tester) async {
    await pump(tester, HangmanCategoryScreen(category: 'حيوانات', onStart: () {}, onBack: () {}));
    await _write(tester, '04_category');
  });

  testWidgets('a fresh round', (WidgetTester tester) async {
    final HangmanRound round = HangmanRound(
      secret: HangmanSecret.parse('تمساح'),
      category: 'حيوانات',
    );
    await pump(tester, HangmanRoundScreen(round: round, onPlayAgain: () {}, onExit: () {}));
    await _write(tester, '05_round_fresh');
  });

  testWidgets('a round in progress', (WidgetTester tester) async {
    final HangmanRound round = HangmanRound(secret: HangmanSecret.parse('ملوخية'), category: null);
    round.guess('ب');
    round.guess('م');
    round.guess('ت');
    round.guess('ل');
    round.guess('ن');
    await pump(tester, HangmanRoundScreen(round: round, onPlayAgain: () {}, onExit: () {}));
    await _write(tester, '06_round_mid');
  });

  testWidgets('a lost round, the face drawn', (WidgetTester tester) async {
    final HangmanRound round = HangmanRound(secret: HangmanSecret.parse('ملوخية'));
    for (final String letter in 'بتثجحندذ'.split('')) {
      round.guess(letter);
    }
    await pump(tester, HangmanRoundScreen(round: round, onPlayAgain: () {}, onExit: () {}));
    await _write(tester, '07_round_lost');
  });

  testWidgets('a won round', (WidgetTester tester) async {
    final HangmanRound round = HangmanRound(
      secret: HangmanSecret.parse('تمساح'),
      category: 'حيوانات',
    );
    for (final String letter in <String>['ت', 'م', 'س', 'ا', 'ح']) {
      round.guess(letter);
    }
    await pump(tester, HangmanRoundScreen(round: round, onPlayAgain: () {}, onExit: () {}));
    await _write(tester, '08_round_won');
  });
}
