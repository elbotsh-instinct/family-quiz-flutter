import 'package:family_quiz/core/performance/quality_tier.dart';

/// The one place that decides the tier.
///
/// Nothing else in the app looks at the device. When real probing lands it goes
/// here — RAM class, core count, GPU renderer string — and every screen inherits
/// the answer through [QualityProfile].
abstract interface class QualityProbe {
  Future<QualityTier> resolve();
}

/// Stub used today: the tier is whatever was asked for, defaulting to medium.
///
/// The real probe is deliberately not written yet; this seam exists so the board
/// and Millionaire lanes cannot hardcode their own assumptions in the meantime.
class StubQualityProbe implements QualityProbe {
  const StubQualityProbe([this.tier = QualityTier.medium]);

  final QualityTier tier;

  @override
  Future<QualityTier> resolve() async => tier;
}

/// Resolves the tier for a run, honouring the test override first.
///
/// Override on a fast device to see the worst case without buying hardware:
///
/// ```bash
/// flutter run --dart-define=QUALITY_TIER=low
/// flutter test --dart-define=QUALITY_TIER=low
/// ```
QualityProbe resolveQualityProbe({QualityProbe? probe, String? override}) {
  final QualityTier? forced = QualityTier.fromWire(override ?? _defineOverride);
  if (forced != null) {
    return StubQualityProbe(forced);
  }
  return probe ?? const StubQualityProbe();
}

const String _defineOverride = String.fromEnvironment('QUALITY_TIER');
