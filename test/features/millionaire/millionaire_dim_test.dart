import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';


/// The report was that the studio dims to half light and the question goes with
/// it, unreadable, with no way back. The dim is the set's: the backdrop and the
/// glow fade and the host steps back, and the plate the player is reading is not
/// supposed to move at all. This holds that line while the room is at its
/// darkest, which is the locked beat.
void main() {
  setUpAll(() async {
    // A decode is real async work, and a widget test's fake clock never finishes
    // it: the host would simply be missing from the tree this test walks.
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
  });

  Widget frame(Widget child) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (BuildContext context, Widget? inner) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: inner ?? const SizedBox.shrink(),
        );
      },
      home: Scaffold(
        backgroundColor: AppColors.ink,
        body: WarmBackground(
          accent: ModeAccent.sapphire,
          child: SafeArea(child: child),
        ),
      ),
    );
  }

  /// Everything above [target] that can take light away from it.
  List<double> dimmers(WidgetTester tester, Finder target) {
    final List<double> values = <double>[];
    tester.element(target).visitAncestorElements((Element element) {
      final Widget widget = element.widget;
      if (widget is Opacity) {
        values.add(widget.opacity);
      } else if (widget is FadeTransition) {
        values.add(widget.opacity.value);
      }
      return true;
    });
    return values;
  }

  testWidgets('الخافت بيسكن الاستوديو، والسؤال بيفضل على نوره', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final MillionaireBank bank = MillionaireBank.parse(
      File(kMillionaireBankAsset).readAsStringSync(),
    );
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');

    await tester.pumpWidget(frame(MillionaireQuestionScreen(game: game)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(LozengePlate).at(2));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('نهائي'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 900));

    expect(game.phase, MillionairePhase.locked, reason: 'لازم نكون في لحظة القفل، وهي أغمق لحظة');

    final Finder prompt = find.text(game.question!.prompt);
    expect(prompt, findsOneWidget);
    final List<double> onTheQuestion = dimmers(tester, prompt);
    expect(
      onTheQuestion.every((double v) => v > 0.999),
      isTrue,
      reason: 'حاجة بتخافت السؤال: $onTheQuestion',
    );

    // And the room really is down, or the check above proves nothing: the host
    // is what the dim is allowed to reach, and he is the same screen's tell.
    final HostFigure host = tester.widget<HostFigure>(find.byType(HostFigure));
    expect(
      host.opacity,
      lessThan(0.75),
      reason: 'الخافت مش واصل للاستوديو، فالاختبار مش بيختبر حاجة',
    );
  });
}
