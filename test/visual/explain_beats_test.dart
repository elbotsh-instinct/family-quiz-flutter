import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

const Key _shot = Key('tmp.beat.shot');
const Size _box = Size(364, 867);

void main() {
  setUpAll(() async {
    await loadTestFonts();
  });

  testWidgets('three beats', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const MillionaireMode mode = MillionaireMode();
    final List<String> clauses =
        MillionaireExplainCaption.clausesOf(<String>[MillionaireStrings.explainer]);

    for (final double at in <double>[6.72, 15.40, 20.50]) {
      final int index = MillionaireExplainCaption.indexAt(at);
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
          home: Scaffold(
            backgroundColor: const Color(0xFF060911),
            body: Center(
              child: SizedBox.fromSize(
                size: _box,
                child: RepaintBoundary(
                  key: _shot,
                  child: MillionaireExplainStage(
                    seconds: at,
                    title: mode.title,
                    accent: mode.accent.color,
                    sentence: clauses[index.clamp(0, clauses.length - 1)],
                    sentenceIndex: index,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final RenderRepaintBoundary b = tester.renderObject(find.byKey(_shot)) as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final ui.Image image = await b.toImage(pixelRatio: 2);
        final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
        final String name = at.toStringAsFixed(2).replaceAll('.', '_');
        File('/tmp/beats/t_$name.png').writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
      debugPrint('wrote /tmp/beats/t_${at.toStringAsFixed(2)}.png');
    }
  });
}
