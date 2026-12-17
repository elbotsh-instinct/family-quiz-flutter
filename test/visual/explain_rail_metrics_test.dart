@Tags(<String>['golden'])
library;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_rail.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// How wide each amount is drawn, against the column it is drawn in.
///
///   flutter test --run-skipped -t golden test/visual/explain_rail_metrics_test.dart
Widget _frame(Widget stage) => MaterialApp(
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
        backgroundColor: AppColors.ink,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: stage,
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    await loadTestFonts();
    await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
  });

  testWidgets('the rail draws every amount whole', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    const double at = 4.00;
    final List<String> clauses =
        MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);
    await tester.pumpWidget(
      _frame(
        MillionaireExplainStage(
          seconds: at,
          title: 'مسابقات المليونير',
          accent: AppColors.brass,
          sentence: clauses[MillionaireExplainCaption.indexAt(at).clamp(0, clauses.length - 1)],
          sentenceIndex: MillionaireExplainCaption.indexAt(at),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));

    final Rect rail = tester.getRect(find.byType(MillionaireLadderRail));
    debugPrint('RAIL box: ${rail.width.toStringAsFixed(1)} wide at x ${rail.left.toStringAsFixed(1)}');

    int counted = 0;
    for (final Element element in find.byType(Text).evaluate()) {
      final Text text = element.widget as Text;
      final String? data = text.data;
      if (data == null || !RegExp(r'^[\u0660-\u0669\u066C\s]+$').hasMatch(data)) {
        continue;
      }
      final RenderBox box = element.renderObject! as RenderBox;
      final Rect rect = box.localToGlobal(Offset.zero) & box.size;
      counted++;
      debugPrint(
        'AMOUNT "$data" drawn ${box.size.width.toStringAsFixed(1)}x'
        '${box.size.height.toStringAsFixed(1)} at x ${rect.left.toStringAsFixed(1)}..'
        '${rect.right.toStringAsFixed(1)} (rail ${rail.left.toStringAsFixed(0)}..'
        '${rail.right.toStringAsFixed(0)}), '
        '${(box.size.width / rail.width * 100).toStringAsFixed(0)}% of the column, '
        'font ${text.style?.fontSize?.toStringAsFixed(1) ?? "?"}',
      );
      expect(rect.left, greaterThanOrEqualTo(rail.left - 0.5),
          reason: 'an amount starts left of the rail, so it is drawn outside its column');
      expect(rect.right, lessThanOrEqualTo(rail.right + 0.5),
          reason: 'an amount runs past the rail, so it is drawn outside its column');
    }
    debugPrint('AMOUNTS measured: $counted');
    expect(counted, greaterThanOrEqualTo(15), reason: 'not every rung carries an amount');
  });
}
