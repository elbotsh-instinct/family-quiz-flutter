import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:material_ui/material_ui.dart';

/// The ambient glow behind the plates. It belongs to the studio, so it dims with
/// it during the silence.
class MillionaireAmbientGlow extends StatelessWidget {
  const MillionaireAmbientGlow({super.key, required this.dim, required this.beat});

  final double dim;

  /// 0–1 heartbeat, two beats while the silence runs.
  final double beat;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: (1 - 0.8 * dim) * (0.55 + 0.45 * beat),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, 0.45),
              radius: 0.9,
              colors: <Color>[MillionairePalette.amberGlow, MillionairePalette.amberGlowOff],
            ),
          ),
        ),
      ),
    );
  }
}
