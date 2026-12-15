import 'dart:io';
import 'dart:math';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts, settleImages;

void main() {
  testWidgets('the host stands on the question screen, head and shoulders', (
    WidgetTester tester,
  ) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final MillionaireBank bank =
        MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
    final MillionaireGame game = MillionaireGame(
      bank: bank,
      round: bank.deal(random: Random(11)),
      random: Random(11),
    );

    await tester.runAsync(
      () => CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        locale: const Locale('ar', 'EG'),
        supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (BuildContext context, Widget? inner) => Directionality(
          textDirection: TextDirection.rtl,
          child: inner ?? const SizedBox.shrink(),
        ),
        home: Scaffold(body: MillionaireQuestionScreen(game: game)),
      ),
    );
    await tester.pump();
    await settleImages(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(
      CharacterAtlasCache.instance.atlasOf(CharacterId.host),
      isNotNull,
      reason: 'the atlas is what he is drawn from',
    );
    final Finder host = find.byType(HostFigure);
    expect(host, findsOneWidget);
    final Size box = tester.getSize(host);
    expect(box.height, greaterThan(0));
    expect(box.width, greaterThan(0));
    expect(box.width / box.height, closeTo(0.5, 0.01));
  });
}
