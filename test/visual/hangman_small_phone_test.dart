import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/widgets/mode_host.dart';
import 'package:family_quiz/features/hangman/hangman_mode.dart';
import 'package:family_quiz/features/hangman/model/hangman_round.dart';
import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:family_quiz/features/hangman/screens/hangman_round_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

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

  testWidgets('the round page fits the smallest phone', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final HangmanRound round = HangmanRound(secret: HangmanSecret.parse('مستشفى'), category: 'أماكن');
    round.guess('ب');
    round.guess('م');
    round.guess('ت');
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.dark(),
          locale: const Locale('ar', 'EG'),
          supportedLocales: const <Locale>[Locale('ar', 'EG')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: ModeHost(mode: _PageMode(HangmanRoundScreen(round: round, onPlayAgain: () {}, onExit: () {}))),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
  });
}
