import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/file_bank_source.dart';
import 'package:family_quiz/core/performance/quality_probe.dart';
import 'package:family_quiz/core/performance/quality_tier.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

void main() {
  test('boot carries the resolved tier into the app state', () async {
    final AppState state = await AppBootstrap.run(
      source: const FileBankSource(kBankAssetPath),
      qualityProbe: const StubQualityProbe(QualityTier.low),
    );
    expect(state.quality.tier, QualityTier.low);
  });

  testWidgets('the cheap tier drops the ambient layers', (WidgetTester tester) async {
    for (final QualityTier tier in <QualityTier>[QualityTier.low, QualityTier.high]) {
      await tester.pumpWidget(
        AppScope(
          state: AppState(
            registry: buildRegistryForTest(),
            bank: null,
            images: BankImageResolver(bundledRefs: const <String>{}),
            quality: QualityProfile(tier),
          ),
          child: const Directionality(
            textDirection: TextDirection.rtl,
            child: WarmBackground(child: SizedBox.expand()),
          ),
        ),
      );
      final int paints = tester.widgetList<CustomPaint>(find.byType(CustomPaint)).length;
      if (tier == QualityTier.low) {
        expect(paints, 0, reason: 'low tier must not run the vignette shader');
      } else {
        expect(paints, greaterThan(0), reason: 'higher tiers keep the room lighting');
      }
    }
  });
}
