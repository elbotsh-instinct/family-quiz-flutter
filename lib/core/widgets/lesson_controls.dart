import 'dart:async';

import 'package:family_quiz/core/audio/narration.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The narration and the demo follow one playhead, including backgrounding.
class LessonControls extends StatefulWidget {
  const LessonControls({
    super.key,
    required this.clock,
    required this.voice,
    required this.color,
    required this.restart,
    required this.skip,
    this.chapter = 0,
    this.count = 1,
  });

  final AnimationController clock;
  final Narrator? Function() voice;
  final Color color;
  final VoidCallback restart;
  final VoidCallback skip;
  final int chapter;
  final int count;

  @override
  State<LessonControls> createState() => _LessonControlsState();
}

class _LessonControlsState extends State<LessonControls> with WidgetsBindingObserver {
  bool _paused = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive && widget.clock.isAnimating) {
      unawaited(_control(restart: false));
    }
  }

  Future<void> _control({required bool restart}) async {
    if (_busy || (!_paused && !widget.clock.isAnimating)) return;
    final bool pause = !restart && !_paused;
    setState(() => _busy = true);
    widget.clock.stop();
    final Narrator? narrator = widget.voice();
    if (narrator is AudioNarrator) {
      await narrator.control(paused: pause, restart: restart);
    }
    if (!mounted) return;
    if (restart) {
      widget.restart();
    } else if (!pause) {
      widget.clock.forward();
    }
    setState(() {
      _paused = pause;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.inkSoft,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Row(
        children: <Widget>[
          IconButton(
            tooltip: _paused ? 'كمّل الشرح' : 'وقّف الشرح',
            onPressed: _busy ? null : () => unawaited(_control(restart: false)),
            icon: Icon(
              _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: widget.color,
            ),
          ),
          IconButton(
            tooltip: 'من الأول',
            onPressed: _busy ? null : () => unawaited(_control(restart: true)),
            icon: const Icon(Icons.replay_rounded, color: AppColors.cream),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: widget.clock,
              builder: (BuildContext context, Widget? child) => LinearProgressIndicator(
                value: (widget.chapter + widget.clock.value) / widget.count,
                color: widget.color,
                minHeight: 4,
                backgroundColor: AppColors.hairlineStrong,
              ),
            ),
          ),
          TextButton(onPressed: widget.skip, child: const Text('تخطّي')),
        ],
      ),
    );
  }
}
