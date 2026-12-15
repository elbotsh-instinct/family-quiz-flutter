import 'package:family_quiz/core/theme/tokens.dart';
import 'package:flutter/foundation.dart';

/// How much visual work the device can carry.
enum QualityTier {
  /// Old or cheap phone: flat colour, no shadows, no blur, no entrance motion.
  low('low', 'اقتصادي'),

  /// Default. Shadows and gradients yes, blur no.
  medium('medium', 'متوسط'),

  /// Tablet / strong phone: everything, including blur and particles.
  high('high', 'عالي');

  const QualityTier(this.wire, this.label);

  /// Stable id used by `--dart-define=QUALITY_TIER=` and by tests.
  final String wire;

  /// Arabic label for a settings screen later.
  final String label;

  static QualityTier? fromWire(String? value) {
    if (value == null) {
      return null;
    }
    final String needle = value.trim().toLowerCase();
    for (final QualityTier tier in QualityTier.values) {
      if (tier.wire == needle) {
        return tier;
      }
    }
    return null;
  }
}

/// The tier this run plays at, decided once, here.
///
/// There is no device probe. RAM class and core count would cost a plugin and a
/// platform channel to answer a question that is answered once, and a half-built
/// quality system is worse than a constant. A build that needs another tier says
/// so:
///
/// ```bash
/// flutter run --dart-define=QUALITY_TIER=low
/// flutter test --dart-define=QUALITY_TIER=low
/// ```
QualityProfile resolveQualityProfile({String? override}) {
  final QualityTier? forced = QualityTier.fromWire(override ?? _defineOverride);
  return QualityProfile(forced ?? QualityTier.medium);
}

const String _defineOverride = String.fromEnvironment('QUALITY_TIER');

/// The single value the rest of the app reads.
///
/// Widgets ask the profile, not the device: `AppScope.of(context).quality`.
/// Anything expensive gets a flag here first, so the cheap tier can switch it
/// off in one place instead of every screen inventing its own condition.
@immutable
class QualityProfile {
  const QualityProfile(this.tier);

  final QualityTier tier;

  /// What a fresh install gets until the real probe exists.
  static const QualityProfile standard = QualityProfile(QualityTier.medium);

  bool get useShadows => tier != QualityTier.low;
  bool get useBlur => tier == QualityTier.high;

  /// The vignette and the extra accent glow are shader work; skip them on low.
  bool get useAmbientLayers => tier != QualityTier.low;

  bool get useEntranceMotion => tier != QualityTier.low;

  /// Frames of the entrance animation; zero on low.
  Duration get entranceDuration => useEntranceMotion ? AppMotion.entrance : Duration.zero;

  /// Decorative particles a mode may draw. Zero means draw none.
  int get particleBudget => switch (tier) {
    QualityTier.low => 0,
    QualityTier.medium => 8,
    QualityTier.high => 24,
  };

  /// Largest width an image is decoded at, so a 4K photo cannot blow the heap on
  /// a 1 GB phone.
  int get maxImageWidth => switch (tier) {
    QualityTier.low => 640,
    QualityTier.medium => 1080,
    QualityTier.high => 1600,
  };

  @override
  bool operator ==(Object other) => other is QualityProfile && other.tier == tier;

  @override
  int get hashCode => tier.hashCode;

  @override
  String toString() => 'QualityProfile(${tier.wire})';
}
