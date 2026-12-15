import 'package:family_quiz/core/performance/quality_probe.dart';
import 'package:family_quiz/core/performance/quality_tier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QualityTier', () {
    test('parses its wire id, case and spaces included', () {
      expect(QualityTier.fromWire('low'), QualityTier.low);
      expect(QualityTier.fromWire(' MEDIUM '), QualityTier.medium);
      expect(QualityTier.fromWire('high'), QualityTier.high);
      expect(QualityTier.fromWire('ultra'), isNull);
      expect(QualityTier.fromWire(null), isNull);
    });

    test('every tier has an Arabic label', () {
      for (final QualityTier tier in QualityTier.values) {
        expect(tier.label, isNotEmpty);
      }
    });
  });

  group('QualityProfile', () {
    test('the cheap tier is genuinely cheap', () {
      const QualityProfile low = QualityProfile(QualityTier.low);
      expect(low.useShadows, isFalse);
      expect(low.useBlur, isFalse);
      expect(low.useAmbientLayers, isFalse);
      expect(low.useEntranceMotion, isFalse);
      expect(low.entranceDuration, Duration.zero);
      expect(low.particleBudget, 0);
      expect(low.maxImageWidth, lessThanOrEqualTo(640));
    });

    test('capabilities only grow with the tier', () {
      const QualityProfile low = QualityProfile(QualityTier.low);
      const QualityProfile medium = QualityProfile(QualityTier.medium);
      const QualityProfile high = QualityProfile(QualityTier.high);

      expect(medium.particleBudget, greaterThanOrEqualTo(low.particleBudget));
      expect(high.particleBudget, greaterThanOrEqualTo(medium.particleBudget));
      expect(medium.maxImageWidth, greaterThanOrEqualTo(low.maxImageWidth));
      expect(high.maxImageWidth, greaterThanOrEqualTo(medium.maxImageWidth));
      expect(high.useBlur, isTrue);
      expect(medium.useBlur, isFalse);
      expect(high.useShadows, isTrue);
    });

    test('the default is the middle tier', () {
      expect(QualityProfile.standard.tier, QualityTier.medium);
    });
  });

  group('probe', () {
    test('the stub answers with what it was given', () async {
      expect(await const StubQualityProbe(QualityTier.high).resolve(), QualityTier.high);
      expect(await const StubQualityProbe().resolve(), QualityTier.medium);
    });

    test('an explicit override wins over the probe', () async {
      final QualityProbe probe = resolveQualityProbe(
        probe: const StubQualityProbe(QualityTier.high),
        override: 'low',
      );
      expect(await probe.resolve(), QualityTier.low);
    });

    test('a nonsense override falls back to the probe', () async {
      final QualityProbe probe = resolveQualityProbe(
        probe: const StubQualityProbe(QualityTier.high),
        override: 'potato',
      );
      expect(await probe.resolve(), QualityTier.high);
    });
  });
}
