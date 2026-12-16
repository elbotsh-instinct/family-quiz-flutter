/// Region empty share: the measure the void guard is blind to.
///
/// The void guard asks one question - is there a single big hole - and answers
/// it with the largest axis-aligned rectangle of empty pixels. The money column
/// at t=15.40 on the millionaire is 84.1% empty and scored 1.7% under it,
/// because the beam and the host's silhouette cut the column into pieces. So a
/// region can do nothing and the guard cannot see it.
///
/// This file asks the other question: how much of a named region does nothing.
/// A pixel carries structure when the standard deviation of its 9x9
/// neighbourhood exceeds [kStructureFloor] of 255 - the same mask the void guard
/// uses, so the two numbers are comparable - and the rest is empty. It reports,
/// per screen: the frame's overall empty share, a 4x8 tile map so a fragmented
/// hole still shows up, the largest empty rectangle for cross-reference, and the
/// empty share of any region named for that screen.
///
/// REPORT ONLY, and it asserts nothing on purpose. There is no threshold yet: a
/// limit invented before the distribution exists would be a number picked to
/// match whatever the screens already do. This pass prints the distribution
/// across every screen the app ships and the two explainers, and a threshold can
/// be argued from that. It also writes each frame to /tmp/regions so the named
/// regions can be read against the pixels instead of guessed.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_start_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_result_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_setup_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_explain_stage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/frame_assertions.dart';
import '../support/test_harness.dart';

const double kStructureFloor = 3.0;

/// The structure window in LOGICAL pixels, which is the only unit two harnesses
/// can agree on. It is 4.5 because that is what the void guard has always used:
/// its 9 px window at pixelRatio 2. The same frame scores 71.3% with this window
/// at 824x1830, 58.0% at 412x915 with a 9 px window, 48.0% with 13 px and 37.8%
/// with 17 px - same pixels, four answers - so the window and the capture are
/// printed on every line and fixed here rather than left implicit.
const double kWindowLogical = 4.5;
const double kCaptureRatio = 2.0;
const int kTilesAcross = 4;
const int kTilesDown = 8;

late AppState _state;
late QuestionBank _bank;

/// The app's chrome, exactly as the screens get it.
Widget _chrome(Widget content) => AppScope(
  state: _state,
  child: MaterialApp(
    theme: AppTheme.dark(),
    debugShowCheckedModeBanner: false,
    // The app sets Arabic and an explicit RTL Directionality (lib/app/app.dart
    // line 47). Without this the screens are painted MIRRORED: a Row's first
    // child lands on the left, so the category labels sat at the left edge, the
    // host on the right and the ladder's tiles in the wrong order. The first
    // version of this file measured all eight app screens that way.
    locale: const Locale('ar', 'EG'),
    supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (BuildContext context, Widget? inner) => Directionality(
      textDirection: TextDirection.rtl,
      child: inner ?? const SizedBox.shrink(),
    ),
    home: Scaffold(
      backgroundColor: AppColors.ink,
      body: WarmBackground(child: SafeArea(child: content)),
    ),
  ),
);

/// The explainers as the product shows them: a fixed box on the dark room.
Widget _stage(Widget stage) => MaterialApp(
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
  home: Scaffold(
    backgroundColor: const Color(0xFF060911),
    body: Center(
      child: SizedBox.fromSize(size: const Size(364, 867), child: stage),
    ),
  ),
);

Future<({Uint8List px, int w, int h, Uint8List png})> _capture(WidgetTester tester) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(frameScanKey)) as RenderRepaintBoundary;
  late Uint8List px;
  late Uint8List png;
  late int w;
  late int h;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: kCaptureRatio);
    final ByteData? raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final ByteData? encoded = await image.toByteData(format: ui.ImageByteFormat.png);
    px = raw!.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes);
    png = encoded!.buffer.asUint8List(encoded.offsetInBytes, encoded.lengthInBytes);
    w = image.width;
    h = image.height;
    image.dispose();
  });
  return (px: px, w: w, h: h, png: png);
}

/// Structure mask: true where something is drawn. Identical to the void guard's.
List<bool> _structure(Uint8List px, int w, int h, int window) {
  final int n = w * h;
  final Float64List g = Float64List(n);
  for (int i = 0; i < n; i++) {
    g[i] = (px[i * 4] + px[i * 4 + 1] + px[i * 4 + 2]) / 3.0;
  }
  final Float64List s1 = Float64List((w + 1) * (h + 1));
  final Float64List s2 = Float64List((w + 1) * (h + 1));
  for (int y = 0; y < h; y++) {
    double row1 = 0;
    double row2 = 0;
    for (int x = 0; x < w; x++) {
      final double v = g[y * w + x];
      row1 += v;
      row2 += v * v;
      s1[(y + 1) * (w + 1) + x + 1] = s1[y * (w + 1) + x + 1] + row1;
      s2[(y + 1) * (w + 1) + x + 1] = s2[y * (w + 1) + x + 1] + row2;
    }
  }
  double box(Float64List s, int x0, int y0, int x1, int y1) =>
      s[y1 * (w + 1) + x1] - s[y0 * (w + 1) + x1] - s[y1 * (w + 1) + x0] + s[y0 * (w + 1) + x0];

  final int r = window ~/ 2;
  final List<bool> out = List<bool>.filled(n, false);
  for (int y = 0; y < h; y++) {
    final int y0 = math.max(0, y - r);
    final int y1 = math.min(h, y + r + 1);
    for (int x = 0; x < w; x++) {
      final int x0 = math.max(0, x - r);
      final int x1 = math.min(w, x + r + 1);
      final double area = ((x1 - x0) * (y1 - y0)).toDouble();
      final double mean = box(s1, x0, y0, x1, y1) / area;
      final double meanSq = box(s2, x0, y0, x1, y1) / area;
      final double variance = math.max(0, meanSq - mean * mean);
      out[y * w + x] = math.sqrt(variance) > kStructureFloor;
    }
  }
  return out;
}

double _emptyShare(List<bool> structure, int w, int x0, int y0, int x1, int y1) {
  int empty = 0;
  for (int y = y0; y < y1; y++) {
    for (int x = x0; x < x1; x++) {
      if (!structure[y * w + x]) empty++;
    }
  }
  return empty / ((x1 - x0) * (y1 - y0));
}

/// The void guard's number, kept for cross-reference: largest axis-aligned
/// rectangle of empty pixels as a share of the frame.
double _largestEmpty(List<bool> structure, int w, int h) {
  final Int32List heights = Int32List(w);
  int bestArea = 0;
  final List<int> stackX = <int>[];
  final List<int> stackH = <int>[];
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      heights[x] = structure[y * w + x] ? 0 : heights[x] + 1;
    }
    stackX.clear();
    stackH.clear();
    for (int x = 0; x <= w; x++) {
      final int cur = x < w ? heights[x] : 0;
      int start = x;
      while (stackH.isNotEmpty && stackH.last >= cur) {
        final int hh = stackH.removeLast();
        final int sx = stackX.removeLast();
        final int area = hh * (x - sx);
        if (area > bestArea) bestArea = area;
        start = sx;
      }
      stackX.add(start);
      stackH.add(cur);
    }
  }
  return bestArea / (w * h);
}

class _Region {
  const _Region(this.label, this.left, this.top, this.right, this.bottom);
  final String label;
  final double left, top, right, bottom;
}

Future<void> _measure(
  WidgetTester tester,
  String name,
  Widget screen, {
  List<_Region> regions = const <_Region>[],
}) async {
  // The same pump the frame guards use: settle, and decode images. A plain
  // pump() caught the home screen before its cards were built and reported a
  // 97% empty frame that was really a frame that had not arrived - the exact
  // failure this instrument exists to avoid, so it uses the settled pump.
  await pumpForScan(tester, screen);

  final ({Uint8List px, int w, int h, Uint8List png}) shot = await _capture(tester);
  // Odd, so the window has a centre pixel.
  final int window = math.max(3, (kWindowLogical * kCaptureRatio).round() | 1);
  final List<bool> structure = _structure(shot.px, shot.w, shot.h, window);

  final Directory dir = Directory('/tmp/regions');
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(shot.png);

  final double overall = _emptyShare(structure, shot.w, 0, 0, shot.w, shot.h);
  final double largest = _largestEmpty(structure, shot.w, shot.h);

  final StringBuffer tiles = StringBuffer();
  for (int row = 0; row < kTilesDown; row++) {
    tiles.write('\n    r$row ');
    for (int col = 0; col < kTilesAcross; col++) {
      final int x0 = (shot.w * col / kTilesAcross).floor();
      final int x1 = (shot.w * (col + 1) / kTilesAcross).floor();
      final int y0 = (shot.h * row / kTilesDown).floor();
      final int y1 = (shot.h * (row + 1) / kTilesDown).floor();
      final double share = _emptyShare(structure, shot.w, x0, y0, x1, y1);
      tiles.write('${(share * 100).round().toString().padLeft(3)}% ');
    }
  }

  debugPrint(
    'REGION $name ${shot.w}x${shot.h} win=${window}px '
    '(${kWindowLogical.toStringAsFixed(1)} logical @${kCaptureRatio}x): overall empty '
    '${(overall * 100).toStringAsFixed(1)}%; largest empty rectangle '
    '${(largest * 100).toStringAsFixed(1)}%; tiles (col x row, share of the tile '
    'that does nothing):$tiles',
  );

  for (final _Region region in regions) {
    final int x0 = (shot.w * region.left).floor();
    final int x1 = (shot.w * region.right).floor();
    final int y0 = (shot.h * region.top).floor();
    final int y1 = (shot.h * region.bottom).floor();
    final double share = _emptyShare(structure, shot.w, x0, y0, x1, y1);
    debugPrint(
      'REGION $name / ${region.label} '
      '(x ${(region.left * 100).round()}..${(region.right * 100).round()}%, '
      'y ${(region.top * 100).round()}..${(region.bottom * 100).round()}%): '
      '${(share * 100).toStringAsFixed(1)}% empty',
    );
  }
}

void main() {
  late MillionaireBank millionaireBank;

  setUpAll(() async {
    await loadTestFonts();
    _state = await prepareTestApp();
    _bank = _state.bank!;
    millionaireBank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('home', (WidgetTester tester) async {
    phone(tester);
    // With a seat already chosen, which is the home a family sees from the
    // second night on. Without one the first-launch picker is the screen.
    final MemorySeatStore store = MemorySeatStore();
    store.seats[AppRoutes.familySeat] = const SeatCharacter(id: CharacterId.girl, name: null);
    await _measure(tester, 'home', FamilyQuizApp(state: _state, seatStore: store));
  });

  testWidgets('characters', (WidgetTester tester) async {
    phone(tester);
    await _measure(tester, 'characters', _chrome(const CharacterScreen()));
  });

  testWidgets('quiz board', (WidgetTester tester) async {
    phone(tester);
    final QuizGame game = QuizGame(bank: _bank, seed: 7)..startGame();
    await _measure(
      tester,
      'quiz_board',
      _chrome(QuizBoardScreen(game: game, onToast: (String _) {})),
      regions: const <_Region>[
        _Region('header', 0.0, 0.0, 1.0, 0.12),
        _Region('columns', 0.0, 0.12, 1.0, 0.78),
        _Region('footer card', 0.0, 0.78, 1.0, 1.0),
      ],
    );
  });

  testWidgets('quiz question', (WidgetTester tester) async {
    phone(tester);
    final QuizGame game = QuizGame(bank: _bank, seed: 7)..startGame();
    final int category = game.categories.indexWhere(game.isCategoryPlayable);
    game.openQuestion(category, 1);
    await _measure(
      tester,
      'quiz_question',
      _chrome(
        QuizQuestionScreen(game: game, onToast: (String _) {}, onExplainLifeline: (int _) {}),
      ),
      regions: const <_Region>[
        _Region('header', 0.0, 0.0, 1.0, 0.14),
        _Region('card body', 0.06, 0.14, 0.94, 0.80),
        _Region('plates', 0.06, 0.80, 0.94, 1.0),
      ],
    );
  });

  testWidgets('quiz result, fresh tie', (WidgetTester tester) async {
    phone(tester);
    final QuizGame game = QuizGame(bank: _bank, seed: 7)..startGame();
    await _measure(
      tester,
      'quiz_result_tie',
      _chrome(QuizResultScreen(game: game)),
      regions: const <_Region>[
        _Region('score panel', 0.0, 0.10, 1.0, 0.50),
        _Region('highlights strip', 0.0, 0.50, 1.0, 0.85),
      ],
    );
  });

  testWidgets('quiz result, played', (WidgetTester tester) async {
    phone(tester);
    final QuizGame game = QuizGame(bank: _bank, seed: 7)..startGame();
    for (int i = 0; i < 6 && game.phase == QuizPhase.board; i++) {
      final int category = game.categories.indexWhere(game.isCategoryPlayable);
      if (category < 0 || !game.openQuestion(category, i % 3)) break;
      game.award();
    }
    await _measure(
      tester,
      'quiz_result_played',
      _chrome(QuizResultScreen(game: game)),
      regions: const <_Region>[
        _Region('score panel', 0.0, 0.10, 1.0, 0.50),
        _Region('highlights strip', 0.0, 0.50, 1.0, 0.85),
      ],
    );
  });

  testWidgets('millionaire start', (WidgetTester tester) async {
    phone(tester);
    await _measure(
      tester,
      'millionaire_start',
      _chrome(MillionaireStartScreen(onStart: (String _) {})),
      regions: const <_Region>[
        _Region('title block', 0.0, 0.05, 1.0, 0.45),
        _Region('ladder preview', 0.0, 0.45, 1.0, 0.90),
      ],
    );
  });

  testWidgets('millionaire question', (WidgetTester tester) async {
    phone(tester);
    final MillionaireRound round = millionaireBank.deal(random: math.Random(11));
    final MillionaireGame game =
        MillionaireGame(bank: millionaireBank, round: round, random: math.Random(11));
    await _measure(
      tester,
      'millionaire_question',
      _chrome(MillionaireQuestionScreen(game: game)),
      regions: const <_Region>[
        _Region('header', 0.0, 0.0, 1.0, 0.10),
        _Region('question card', 0.0, 0.10, 1.0, 0.45),
        _Region('plates', 0.0, 0.45, 1.0, 0.72),
        _Region('rail', 0.0, 0.72, 1.0, 0.90),
      ],
    );
  });


  testWidgets('quiz setup', (WidgetTester tester) async {
    phone(tester);
    final QuizGame game = QuizGame(bank: _bank, seed: 7);
    await _measure(
      tester,
      'quiz_setup',
      _chrome(QuizSetupScreen(game: game)),
      regions: const <_Region>[
        _Region('team name fields', 0.0, 0.05, 1.0, 0.45),
        _Region('row picker', 0.0, 0.45, 1.0, 0.75),
        _Region('start button', 0.0, 0.75, 1.0, 1.0),
      ],
    );
  });

  // NOT MEASURED: the millionaire end screen. It needs a run that has banked a
  // rung, because `walkAway()` refuses at rung 1 (`canWalkAway` is false until
  // something is banked), and a fixture that forces the phase would be a frame
  // the player never sees. It goes in with a played-round fixture, not a rushed
  // one.

  testWidgets('quiz explainer at the halving', (WidgetTester tester) async {
    phone(tester);
    const QuizMode mode = QuizMode();
    final List<String> clauses = QuizExplainCaption.clausesOf(<String>[QuizStrings.explainer]);
    const double at = 16.40;
    final int index = QuizExplainCaption.indexAt(at);
    await _measure(
      tester,
      'quiz_explainer_16_40',
      _stage(
        QuizExplainStage(
          seconds: at,
          title: mode.title,
          accent: mode.accent.color,
          sentence: clauses[index.clamp(0, clauses.length - 1)],
          sentenceIndex: index,
        ),
      ),
      regions: const <_Region>[
        _Region('header row', 0.0, 0.0, 1.0, 0.14),
        _Region('board', 0.0, 0.14, 1.0, 0.72),
        _Region('focus band', 0.0, 0.72, 1.0, 0.88),
        _Region('caption', 0.0, 0.88, 1.0, 1.0),
      ],
    );
  });

  testWidgets('millionaire explainer at the havens', (WidgetTester tester) async {
    phone(tester);
    const MillionaireMode mode = MillionaireMode();
    final List<String> clauses =
        MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);
    const double at = 12.00;
    final int index = MillionaireExplainCaption.indexAt(at);
    await _measure(
      tester,
      'millionaire_explainer_12_00',
      _stage(
        MillionaireExplainStage(
          seconds: at,
          title: mode.title,
          accent: mode.accent.color,
          sentence: clauses[index.clamp(0, clauses.length - 1)],
          sentenceIndex: index,
        ),
      ),
      regions: const <_Region>[
        _Region('header row', 0.0, 0.0, 1.0, 0.12),
        _Region('ladder column', 0.0, 0.12, 0.36, 0.90),
        _Region('money column', 0.36, 0.12, 0.72, 0.90),
        _Region('host column', 0.72, 0.12, 1.0, 0.90),
      ],
    );
  });
}
