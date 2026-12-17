import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

void main() {
  testWidgets('probe', (WidgetTester tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(412, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: Container(
              color: AppColors.ink,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('١ نص بستايل التطبيق', style: AppTypography.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  const Text('٢ نص بستايل فاضي', style: TextStyle(fontSize: 13, color: AppColors.cream)),
                  const SizedBox(height: 8),
                  Text('٣ نص بفونت القاهرة', style: AppTypography.textTheme.bodySmall!.copyWith(fontFamily: 'Cairo')),
                  const SizedBox(height: 8),
                  const Text('٤ latin text', style: TextStyle(fontSize: 13, color: AppColors.cream)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final RenderRepaintBoundary boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final ui.Image shot = await boundary.toImage(pixelRatio: 2);
      final ByteData? data = await shot.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/shots/_probe.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
