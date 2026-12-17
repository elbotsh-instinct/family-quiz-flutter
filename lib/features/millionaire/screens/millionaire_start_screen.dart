import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_ladder_card.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_room.dart';
import 'package:material_ui/material_ui.dart';

/// Before the first rung: the name the host will use, and one line of rules.
///
/// The name is the only thing the player types in the whole mode, and it is the
/// reason the start screen exists: the host says it out loud on every question,
/// so an empty field falls back to «بطلنا» rather than to silence.
///
/// It is the studio, not the app's warm room: the player walks off this screen
/// into the question screen, and a cream card with a rounded button between the
/// two made the mode look like two apps. The words, the field, the ladder and
/// what the button does are unchanged — only the set they are played on is the
/// mode's own.
class MillionaireStartScreen extends StatefulWidget {
  const MillionaireStartScreen({
    super.key,
    required this.onStart,
    this.onResume,
    this.initialName = '',
    this.compact = false,
  });

  final ValueChanged<String> onStart;

  /// Offered only when a run is saved. The run is never entered on the player's
  /// behalf: an old name and an old rung appearing as if they were this
  /// player's is how «أحمد» turned up in a bubble nobody typed.
  final VoidCallback? onResume;
  final String initialName;
  final bool compact;

  @override
  State<MillionaireStartScreen> createState() => _MillionaireStartScreenState();
}

class _MillionaireStartScreenState extends State<MillionaireStartScreen> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _start() => widget.onStart(_controller.text);

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final bool narrow = size.width < 360;
    final double stageHeight = size.height * (narrow ? 0.16 : 0.28);

    return MillionaireRoom(
      stageHeight: stageHeight,
      dim: const AlwaysStoppedAnimation<double>(1),
      level: 1,
      beat: 0,
      backdropAlignment: narrow ? const Alignment(0, 0.25) : Alignment.topCenter,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, stageHeight * (narrow ? 0.45 : 0.55), 18, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              GameMotion(
                event: MillionaireStrings.startTitle,
                duration: const Duration(milliseconds: 680),
                beat: MotionBeat.land,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    MillionaireStrings.startTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: MillionairePalette.amber,
                      fontSize: widget.compact ? (narrow ? 24 : 28) : 34,
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                      shadows: const <Shadow>[
                        Shadow(
                          color: MillionairePalette.titleShadow,
                          blurRadius: 10,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: narrow ? 6 : 8),
              Text(
                MillionaireStrings.startBody,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: MillionairePalette.cream.withValues(alpha: 0.82),
                  fontSize: narrow ? 12 : 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
              SizedBox(height: narrow ? 10 : 14),
              _NamePlate(controller: _controller, narrow: narrow, onSubmitted: (_) => _start()),
              SizedBox(height: narrow ? 10 : 14),
              // The ladder is the mode's signature object, so the first thing a
              // player sees is the whole of it.
              const Expanded(child: MillionaireLadderCard()),
              if (widget.onResume != null) ...<Widget>[
                SizedBox(height: narrow ? 8 : 10),
                LozengePlate(
                  label: MillionaireStrings.resume,
                  height: narrow ? 44 : 48,
                  fontSize: narrow ? 14 : 15,
                  onTap: widget.onResume!,
                ),
              ],
              SizedBox(height: narrow ? 10 : 14),
              LozengePlate(
                label: MillionaireStrings.start,
                prominent: true,
                height: narrow ? 48 : 54,
                fontSize: narrow ? 15 : 16,
                onTap: _start,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The name field, in the mode's one shape: a lozenge with the field inside it,
/// the label above the text and the fallback note under it.
class _NamePlate extends StatelessWidget {
  const _NamePlate({required this.controller, required this.narrow, required this.onSubmitted});

  final TextEditingController controller;
  final bool narrow;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: const LozengeShape(point: 18),
      child: Container(
        color: MillionairePalette.amber.withValues(alpha: 0.55),
        child: Padding(
          padding: const EdgeInsets.all(1.5),
          child: ClipPath(
            clipper: const LozengeShape(point: 17),
            child: Container(
              color: MillionairePalette.navy.withValues(alpha: 0.94),
              padding: EdgeInsets.symmetric(horizontal: 26, vertical: narrow ? 6 : 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    MillionaireStrings.nameLabel,
                    style: TextStyle(
                      color: MillionairePalette.dim,
                      fontSize: narrow ? 10 : 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  TextField(
                    controller: controller,
                    textAlign: TextAlign.center,
                    textInputAction: TextInputAction.done,
                    onSubmitted: onSubmitted,
                    style: TextStyle(
                      color: MillionairePalette.cream,
                      fontSize: narrow ? 15 : 17,
                      fontWeight: FontWeight.w800,
                    ),
                    cursorColor: MillionairePalette.amber,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: MillionaireStrings.namePlaceholder,
                      hintStyle: TextStyle(
                        color: MillionairePalette.dim.withValues(alpha: 0.6),
                        fontSize: narrow ? 13 : 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    MillionaireStrings.nameHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: MillionairePalette.dim.withValues(alpha: 0.75),
                      fontSize: narrow ? 9 : 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
