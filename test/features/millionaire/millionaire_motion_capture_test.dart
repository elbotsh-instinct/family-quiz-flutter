@Tags(<String>['capture'])
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_end_screen.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts, settleImages;

/// Records the built screen, frame by frame, for the stage's motion clip.
///
/// It is a capture, not a storyboard: every frame is the real widget tree with
/// the real animation clock advanced 1/12 s at a time, so the clip shows what
/// the app does and not what a mock hoped it would do.
///
/// It is a CAPTURE, not a gate, and it is tagged `capture` in dart_test.yaml:
/// 148 frames through toByteData cannot finish inside a suite's window, and a
/// run that outlives its window reads in a log exactly like a failure. Run it
/// deliberately:
///
///     flutter test --run-skipped -t capture test/features/millionaire/millionaire_motion_capture_test.dart
///
/// The frames are written to `build/motion_frames/` and ffmpeg turns them into
/// the mp4. They are not goldens: a stored frame would have to be regenerated on
/// every colour or copy change, and a comparison against a stale one fails for a
/// reason nobody is looking for. What this test asserts is the game's state — the
/// lock, the reveal, the spent lifeline — and what it produces is the clip.
const int _frames = 84;
const int _frameMs = 1000 ~/ 12;
const int _pickAt = 600;
const int _lockAt = 1200;

/// The lifeline clip: the audience first, then the 50:50, so one clip carries
/// both the moment a help is spent and the effect it has on the board.
const int _lifelineFrames = 40;
const int _audienceAt = 700;
const int _fiftyAt = 1800;

/// Where the frames go. Gitignored, and rewritten on every run.
const String _frameDir = 'build/motion_frames';

/// The boundary the capture reads. One key, because both clips capture the same
/// widget and a second key would be a second thing to keep in step.
const Key _captureKey = Key('millionaire.motion_capture');

Future<void> _writeFrame(WidgetTester tester, String clip, int index) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_captureKey)) as RenderRepaintBoundary;
  final ui.Image image = (await tester.runAsync(() => boundary.toImage(pixelRatio: 2)))!;
  final ByteData? data = await tester.runAsync<ByteData?>(
    () => image.toByteData(format: ui.ImageByteFormat.png),
  );
  final Directory dir = Directory('$_frameDir/$clip')..createSync(recursive: true);
  File('${dir.path}/frame_${index.toString().padLeft(3, '0')}.png')
      .writeAsBytesSync(data!.buffer.asUint8List());
}

late MillionaireBank bankForClip;

/// The ending clip: the cheque comes down and the run is over. Twenty frames at
/// 24 fps, because the page's one overshoot is 340 ms and at 12 fps the stamp is
/// four frames long, which is not a clip of a movement, it is a slide show.
const int _endFrames = 24;
const int _endFrameMs = 1000 ~/ 24;

Future<void> _captureEnding(WidgetTester tester, String clip, int index) =>
    _writeFrame(tester, clip, index);

void _endMain() {
  testWidgets('the cheque lands: the end of a run, 24 frames at 24fps', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final MillionaireGame game = MillionaireGame(
      bank: bankForClip,
      round: bankForClip.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');
    for (int rung = 1; rung <= 9; rung += 1) {
      game.pick(game.question!.correctIndex);
      game.lock();
      game.reveal();
      game.next();
    }
    game.pick(game.question!.correctIndex);
    game.lock();
    game.reveal();
    expect(game.walkAway(), isTrue);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        locale: const Locale('ar', 'EG'),
        supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (BuildContext context, Widget? inner) => Directionality(
          textDirection: TextDirection.rtl,
          child: inner ?? const SizedBox.shrink(),
        ),
        home: RepaintBoundary(
          key: _captureKey,
          child: Scaffold(
            body: MillionaireEndScreen(game: game, onPlayAgain: () {}, onExit: () {}),
          ),
        ),
      ),
    );
    await tester.pump();
    await settleImages(tester);

    for (int i = 0; i < _endFrames; i++) {
      await _captureEnding(tester, 'end', i);
      await tester.pump(const Duration(milliseconds: _endFrameMs));
    }
    expect(game.isOver, isTrue);
  });
}

void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
    bankForClip = bank;
  });

  testWidgets('the lock and the reveal, 84 frames at 12fps', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        locale: const Locale('ar', 'EG'),
        supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (BuildContext context, Widget? inner) => Directionality(
          textDirection: TextDirection.rtl,
          child: inner ?? const SizedBox.shrink(),
        ),
        home: RepaintBoundary(
          key: _captureKey,
          child: Scaffold(body: MillionaireQuestionScreen(game: game)),
        ),
      ),
    );
    await tester.pump();
    // The clip shows what the player sees, so the studio backdrop has to be
    // decoded before the first frame is written.
    await settleImages(tester);

    final int wrong = (game.question!.correctIndex + 1) % 4;
    bool picked = false;
    bool locked = false;

    for (int i = 0; i < _frames; i++) {
      final int t = i * _frameMs;
      if (!picked && t >= _pickAt) {
        await tester.tap(find.byType(LozengePlate).at(1 + wrong));
        await tester.pump();
        picked = true;
      }
      if (!locked && t >= _lockAt) {
        await tester.tap(find.text('نهائي'));
        await tester.pump();
        locked = true;
      }
      await _writeFrame(tester, 'lock', i);
      await tester.pump(const Duration(milliseconds: _frameMs));
    }

    expect(game.phase, isNot(MillionairePhase.asking));
  });

  testWidgets('the lifelines: spent, and what they do, 40 frames at 12fps', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        locale: const Locale('ar', 'EG'),
        supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (BuildContext context, Widget? inner) => Directionality(
          textDirection: TextDirection.rtl,
          child: inner ?? const SizedBox.shrink(),
        ),
        home: RepaintBoundary(
          key: _captureKey,
          child: Scaffold(body: MillionaireQuestionScreen(game: game)),
        ),
      ),
    );
    await tester.pump();
    await settleImages(tester);

    bool audience = false;
    bool fifty = false;

    for (int i = 0; i < _lifelineFrames; i++) {
      final int t = i * _frameMs;
      if (!audience && t >= _audienceAt) {
        await tester.tap(find.byKey(const Key('lifeline.audience')));
        await tester.pump();
        // A lifeline asks first. The confirm is answered inside the same frame,
        // so the capture's timeline does not move: a dialog left open would be
        // the thing on the glass for the rest of the frames.
        await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
        await tester.pump();
        audience = true;
      }
      if (!fifty && t >= _fiftyAt) {
        await tester.tap(find.byKey(const Key('lifeline.fiftyFifty')));
        await tester.pump();
        await tester.tap(find.text(MillionaireStrings.lfConfirmUse));
        await tester.pump();
        fifty = true;
      }
      await _writeFrame(tester, 'lifelines', i);
      await tester.pump(const Duration(milliseconds: _frameMs));
    }

    expect(game.isUsed(MillionaireLifeline.audience), isTrue);
    expect(game.isUsed(MillionaireLifeline.fiftyFifty), isTrue);
    expect(game.removed.length, 2);
  });

  _endMain();
}
