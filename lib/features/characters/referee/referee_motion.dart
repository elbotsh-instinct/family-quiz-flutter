import 'dart:math' as math;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:material_ui/material_ui.dart';

/// One authored moment of a reaction: a pose, and when it is reached.
///
/// The curve belongs to the segment that *ends* at this key, which is the
/// direction an animator thinks in ("ease into the punch, then hold"), and it
/// keeps the timing numbers next to the pose they belong to.
@immutable
class RefereeKey {
  const RefereeKey(this.at, this.pose, {this.curve = Curves.easeOutCubic});

  /// 0 at the start of the clip, 1 at the end.
  final double at;
  final RefereePose pose;
  final Curve curve;
}

/// A reaction, authored as keys and played once.
///
/// Every clip is built the same way, because that structure is what the study
/// said a game reads: a windup that is visibly *not* the rest pose, an action
/// that arrives fast (2-4 frames), a hold long enough to be seen, and a settle.
/// A clip that eases from one pose straight into another, however well it is
/// drawn, reads as a dissolve rather than as a decision.
@immutable
class RefereeClip {
  const RefereeClip({
    required this.reaction,
    required this.duration,
    required this.keys,
    required this.stance,
    this.breathSeconds = 3.6,
    this.loops = false,
  });

  final RefereeReaction reaction;
  final Duration duration;
  final List<RefereeKey> keys;

  /// Where he stands when the clip is over. The clip's last key is this pose;
  /// it is named separately because the widget holds it for as long as the
  /// reaction lasts, which can be far longer than the clip.
  final RefereePose stance;

  /// One breath cycle while he holds this stance. 3.6 s is 17 breaths a minute,
  /// the middle of the relaxed band; the tension beats run faster.
  final double breathSeconds;

  /// Whether the clip is a loop (the idle) or a one-shot that holds its end.
  final bool loops;

  RefereePose sample(double t) {
    if (keys.isEmpty) {
      return stance;
    }
    final double time = t.clamp(0.0, 1.0);
    if (time <= keys.first.at) {
      return keys.first.pose;
    }
    for (int i = 1; i < keys.length; i++) {
      final RefereeKey a = keys[i - 1];
      final RefereeKey b = keys[i];
      if (time <= b.at) {
        final double span = math.max(b.at - a.at, 1e-6);
        final double raw = ((time - a.at) / span).clamp(0.0, 1.0);
        return RefereePose.lerp(a.pose, b.pose, b.curve.transform(raw));
      }
    }
    return keys.last.pose;
  }
}

/// The stance he stands in for each reaction. Written once, because the clips
/// are all built as "from idle, to here": a reaction that ended somewhere other
/// than its own stance would drift a little further from the truth every time
/// it was played.
abstract final class RefereeStances {
  /// Standing, weight on his far leg, card at his hip, breathing.
  static const RefereePose idle = RefereePose(
    lean: -0.6,
    shift: 1.5,
    headTilt: 1.4,
    headTurn: -1.5,
    nearShoulder: 11,
    nearElbow: 12,
    farShoulder: 13,
    farElbow: 26,
    nearHip: 6,
    nearKnee: 5,
    farHip: 8,
    farKnee: 3,
    browRaise: 0.12,
    mouthSmile: 0.32,
    cardShow: 0.9,
    cardAngle: -14,
  );

  /// A question is open: he leans in and offers the floor with his near palm.
  static final RefereePose listening = idle.copyWith(
    lean: 2.4,
    spineBend: 3,
    hipDrop: -1,
    headPitch: 3,
    headTilt: 0,
    headTurn: 2,
    nearShoulder: 64,
    nearElbow: 20,
    nearWrist: 12,
    farShoulder: 20,
    farElbow: 54,
    cardShow: 1,
    cardAngle: 2,
    browRaise: 0.34,
    browAngle: -0.18,
    mouthSmile: 0.18,
    mouthOpen: 0.1,
  );

  /// The answer is sealed. This is the near-miss beat and it has to read as
  /// suspense in one frame, so the silhouette is a forward lean with both hands
  /// up, not a shrug.
  static final RefereePose locked = idle.copyWith(
    lean: 4.6,
    spineBend: 5,
    hipDrop: -3,
    headPitch: 1,
    headTurn: 0,
    headTilt: -1,
    nearShoulder: 26,
    nearElbow: 152,
    nearWrist: 8,
    farShoulder: 26,
    farElbow: 138,
    cardShow: 1,
    cardAngle: -2,
    browRaise: 0.5,
    browAngle: -0.5,
    eyeOpen: 1.12,
    lookY: -0.15,
    mouthOpen: 0.08,
    mouthSmile: 0.02,
  );

  /// Right: the green card goes up, the chin comes up with it.
  static final RefereePose correct = idle.copyWith(
    lean: -2.2,
    lift: 2,
    squash: 1.02,
    headPitch: -8,
    headTilt: 4,
    nearShoulder: 46,
    nearElbow: 30,
    farShoulder: 166,
    farElbow: 34,
    farWrist: -6,
    cardShow: 1,
    cardRed: 0,
    cardAngle: 8,
    browRaise: 0.72,
    browAngle: 0.1,
    mouthOpen: 0.5,
    mouthSmile: 0.9,
  );

  /// Wrong: the red card turns over and drops, the head shakes, the shoulders
  /// go down. The near hand goes to the back of his neck, which is the one
  /// gesture that says "oh dear" without a face at all.
  static final RefereePose wrong = idle.copyWith(
    lean: 1.4,
    spineBend: 6,
    hipDrop: 7,
    headPitch: 18,
    headTurn: 5,
    headTilt: -3,
    nearShoulder: 68,
    nearElbow: 108,
    nearWrist: 0,
    farShoulder: 8,
    farElbow: 16,
    cardShow: 1,
    cardRed: 1,
    cardAngle: -64,
    browRaise: 0.15,
    browAngle: 0.7,
    eyeOpen: 0.72,
    mouthOpen: 0.12,
    mouthSmile: -0.72,
  );

  /// The game was won: both arms, both feet off the floor.
  static final RefereePose celebrate = idle.copyWith(
    lean: 0,
    lift: 6,
    squash: 1.04,
    headPitch: -13,
    headTilt: 3,
    headTurn: 0,
    nearShoulder: 164,
    nearElbow: 16,
    farShoulder: 164,
    farElbow: 16,
    nearHip: 2,
    farHip: 2,
    nearFootLift: 6,
    farFootLift: 6,
    cardShow: 1,
    cardRed: 0,
    cardAngle: 12,
    browRaise: 0.9,
    browAngle: 0.3,
    mouthOpen: 0.8,
    mouthSmile: 1,
  );

  /// The game was lost. He turns away and covers his eyes: the only reaction
  /// that leaves his face, which is what makes it unmistakable in silence.
  static final RefereePose defeat = idle.copyWith(
    lean: -3.4,
    spineBend: 9,
    hipDrop: 9,
    headPitch: 16,
    headTurn: -24,
    headTilt: -6,
    nearShoulder: 94,
    nearElbow: 218,
    nearWrist: 6,
    farShoulder: 5,
    farElbow: 10,
    cardShow: 0.55,
    cardRed: 1,
    cardAngle: -82,
    browRaise: -0.2,
    browAngle: 0.9,
    eyeOpen: 0.28,
    mouthOpen: 0.04,
    mouthSmile: -0.9,
  );

  /// Nobody answered. Open at both hands, chin up, shoulders lifted: a shrug,
  /// not a slump. Deliberately the opposite silhouette to [defeat] and [wrong],
  /// which both fold downward.
  static final RefereePose timeout = idle.copyWith(
    lean: 0.4,
    lift: 1,
    spineBend: -1,
    headPitch: -11,
    headTilt: 7,
    headTurn: -4,
    nearShoulder: 58,
    nearElbow: 26,
    nearWrist: -22,
    farShoulder: 56,
    farElbow: 24,
    farWrist: 22,
    cardShow: 0.85,
    cardAngle: -26,
    browRaise: 0.8,
    browAngle: 0.55,
    eyeOpen: 1.05,
    mouthSmile: -0.25,
    mouthOpen: 0.08,
    mouthWidth: 0.9,
  );

  /// The other team takes the points. He points across the room with the near
  /// arm and lifts the card in the far hand, and the whole body leans after the
  /// point. The only stance that sends a limb out to the side rather than up.
  static final RefereePose steal = idle.copyWith(
    lean: -4.2,
    shift: -3,
    spineBend: -2,
    headTurn: -20,
    headTilt: -6,
    headPitch: 2,
    nearShoulder: 104,
    nearElbow: 8,
    nearWrist: 0,
    farShoulder: 74,
    farElbow: 34,
    cardShow: 1,
    cardRed: 0,
    cardAngle: 26,
    browRaise: 0.45,
    browAngle: -0.25,
    mouthSmile: 0.55,
    mouthOpen: 0.3,
  );

  /// The spare pose: chin in hand, eyes up, card behind his back.
  static final RefereePose thinking = idle.copyWith(
    lean: 0.8,
    spineBend: 2,
    headPitch: -2,
    headTilt: 8,
    headTurn: 7,
    nearShoulder: 94,
    nearElbow: 210,
    nearWrist: 10,
    farShoulder: 7,
    farElbow: 14,
    cardShow: 0.5,
    cardAngle: -34,
    browRaise: 0.3,
    browAngle: 0.22,
    lookX: -0.5,
    lookY: -0.6,
    mouthSmile: 0.1,
  );
}

/// Every reaction, authored.
///
/// Timings are the app's own vocabulary where they can be ([AppMotion.fast] is
/// 160 ms and most actions land in it), and faster than that where the study
/// said they must be: a windup is 90 ms, because a slow windup reads as a weak
/// action rather than a strong one.
abstract final class RefereeClips {
  static RefereeClip of(RefereeReaction reaction) => switch (reaction) {
    RefereeReaction.idle => idle,
    RefereeReaction.listening => listening,
    RefereeReaction.locked => locked,
    RefereeReaction.correct => correct,
    RefereeReaction.wrong => wrong,
    RefereeReaction.celebrate => celebrate,
    RefereeReaction.defeat => defeat,
    RefereeReaction.thinking => thinking,
    RefereeReaction.timeout => timeout,
    RefereeReaction.steal => steal,
  };

  /// Time runs out. A glance up at the clock, then the shrug arrives: the hands
  /// turn over in 120 ms and the shoulders lift with them, then one small
  /// settle so the shrug has weight rather than being a switch.
  static final RefereeClip timeout = RefereeClip(
    reaction: RefereeReaction.timeout,
    duration: const Duration(milliseconds: 1250),
    stance: RefereeStances.timeout,
    breathSeconds: 3.4,
    keys: <RefereeKey>[
      const RefereeKey(0, RefereeStances.idle),
      RefereeKey(
        0.087,
        RefereeStances.idle.copyWith(headPitch: -9, eyeOpen: 1.15, browRaise: 0.7, lift: 0.5),
        curve: Curves.easeOut,
      ),
      RefereeKey(
        0.186,
        RefereeStances.timeout.copyWith(lift: 3, nearShoulder: 50, farShoulder: 48, squash: 1.02),
        curve: Curves.easeOutQuint,
      ),
      RefereeKey(
        0.26,
        RefereeStances.timeout.copyWith(lift: 1, nearShoulder: 62, farShoulder: 60),
        curve: Curves.easeOutBack,
      ),
      RefereeKey(0.546, RefereeStances.timeout, curve: Curves.easeOut),
      RefereeKey(1, RefereeStances.timeout, curve: Curves.easeOut),
    ],
  );

  /// The steal. The near arm pulls back for 80 ms, then throws out to the side
  /// and slightly past its target before it settles, and the head goes after
  /// the point. The card is up before the arm lands, so the two read as one
  /// statement rather than two gestures.
  static final RefereeClip steal = RefereeClip(
    reaction: RefereeReaction.steal,
    duration: const Duration(milliseconds: 1450),
    stance: RefereeStances.steal,
    breathSeconds: 3.1,
    keys: <RefereeKey>[
      const RefereeKey(0, RefereeStances.idle),
      RefereeKey(
        0.05,
        RefereeStances.idle.copyWith(
          nearShoulder: 26,
          nearElbow: 24,
          headTurn: 4,
          squash: 0.97,
          hipDrop: 4,
        ),
        curve: Curves.easeOut,
      ),
      RefereeKey(
        0.161,
        RefereeStances.steal.copyWith(
          nearShoulder: 118,
          farShoulder: 80,
          lean: -5.6,
          cardAngle: 34,
        ),
        curve: Curves.easeOutQuint,
      ),
      RefereeKey(
        0.236,
        RefereeStances.steal.copyWith(nearShoulder: 98, lean: -3.2),
        curve: Curves.easeOut,
      ),
      RefereeKey(0.51, RefereeStances.steal, curve: Curves.easeOutBack),
      RefereeKey(1, RefereeStances.steal, curve: Curves.easeOut),
    ],
  );

  /// No clip: the stance plus the breath layer, for ever.
  static const RefereeClip idle = RefereeClip(
    reaction: RefereeReaction.idle,
    duration: Duration.zero,
    keys: <RefereeKey>[],
    stance: RefereeStances.idle,
    loops: true,
  );

  static final RefereeClip listening = RefereeClip(
    reaction: RefereeReaction.listening,
    duration: const Duration(milliseconds: 900),
    stance: RefereeStances.listening,
    breathSeconds: 3.2,
    keys: <RefereeKey>[
      const RefereeKey(0, RefereeStances.idle),
      // A small lift before the lean: he takes a breath to speak.
      RefereeKey(0.099, RefereeStances.idle.copyWith(lift: 2, squash: 1.01), curve: Curves.easeOut),
      RefereeKey(
        0.26,
        RefereeStances.listening.copyWith(lean: 3.4, nearShoulder: 58, browRaise: 0.42),
        curve: Curves.easeOutCubic,
      ),
      RefereeKey(0.546, RefereeStances.listening, curve: Curves.easeOutBack),
      RefereeKey(1, RefereeStances.listening, curve: Curves.easeOut),
    ],
  );

  static final RefereeClip locked = RefereeClip(
    reaction: RefereeReaction.locked,
    duration: const Duration(milliseconds: 1100),
    stance: RefereeStances.locked,
    // A held breath is a faster breath: 2.4 s is 25 a minute.
    breathSeconds: 2.4,
    keys: <RefereeKey>[
      const RefereeKey(0, RefereeStances.idle),
      RefereeKey(
        0.30,
        RefereeStances.locked.copyWith(lean: 6.2, hipDrop: -5, eyeOpen: 1.2),
        curve: Curves.easeOutCubic,
      ),
      RefereeKey(0.44, RefereeStances.locked.copyWith(lean: 4.2), curve: Curves.easeOut),
      RefereeKey(1, RefereeStances.locked, curve: Curves.easeOut),
    ],
  );

  /// Anticipation, punch, overshoot, settle, hold.
  ///
  /// The card arm goes *down* 90 ms before it goes up. That is the whole trick:
  /// without it the arm simply arrives, and an arm that arrives is a UI toggle.
  static final RefereeClip correct = RefereeClip(
    reaction: RefereeReaction.correct,
    duration: const Duration(milliseconds: 1500),
    stance: RefereeStances.correct,
    breathSeconds: 3.0,
    keys: <RefereeKey>[
      const RefereeKey(0, RefereeStances.idle),
      RefereeKey(
        0.062,
        RefereeStances.idle.copyWith(
          squash: 0.94,
          hipDrop: 7,
          headPitch: 7,
          farShoulder: 6,
          farElbow: 18,
          cardAngle: -26,
          mouthSmile: 0.1,
        ),
        curve: Curves.easeOut,
      ),
      RefereeKey(
        0.161,
        RefereeStances.correct.copyWith(farShoulder: 158, farElbow: 18, squash: 1.07, lift: 4),
        curve: Curves.easeOutQuint,
      ),
      RefereeKey(
        0.223,
        RefereeStances.correct.copyWith(farShoulder: 176, farElbow: 28, squash: 1.02),
        curve: Curves.easeOut,
      ),
      RefereeKey(
        0.298,
        RefereeStances.correct.copyWith(farShoulder: 162),
        curve: Curves.easeOutBack,
      ),
      RefereeKey(0.616, RefereeStances.correct, curve: Curves.easeOut),
      RefereeKey(1, RefereeStances.correct, curve: Curves.easeOut),
    ],
  );

  /// Freeze, head shake, slump. The shake is three keys, not a sine: a shake
  /// that eases between keys is a wobble, and a wobble is a joke.
  static final RefereeClip wrong = RefereeClip(
    reaction: RefereeReaction.wrong,
    duration: const Duration(milliseconds: 1900),
    stance: RefereeStances.wrong,
    breathSeconds: 3.8,
    keys: <RefereeKey>[
      const RefereeKey(0, RefereeStances.idle),
      RefereeKey(
        0.043,
        RefereeStances.idle.copyWith(eyeOpen: 1.25, mouthOpen: 0.3, browRaise: 0.8, lift: 2),
        curve: Curves.easeOut,
      ),
      RefereeKey(
        0.099,
        RefereeStances.wrong.copyWith(headTurn: -7, cardRed: 1, cardAngle: -40),
        curve: Curves.easeInOut,
      ),
      RefereeKey(0.155, RefereeStances.wrong.copyWith(headTurn: 8), curve: Curves.easeInOut),
      RefereeKey(0.205, RefereeStances.wrong.copyWith(headTurn: -5), curve: Curves.easeInOut),
      RefereeKey(0.26, RefereeStances.wrong.copyWith(headTurn: 3), curve: Curves.easeInOut),
      RefereeKey(0.546, RefereeStances.wrong, curve: Curves.easeOutCubic),
      RefereeKey(1, RefereeStances.wrong, curve: Curves.easeOut),
    ],
  );

  /// A deep crouch, a leap, a landing squash, one smaller bounce, and the arms
  /// stay up. Two bounces, because one is a hop and two is a celebration.
  static final RefereeClip celebrate = RefereeClip(
    reaction: RefereeReaction.celebrate,
    duration: const Duration(milliseconds: 2400),
    stance: RefereeStances.celebrate,
    breathSeconds: 2.8,
    keys: <RefereeKey>[
      const RefereeKey(0, RefereeStances.idle),
      RefereeKey(
        0.074,
        RefereeStances.idle.copyWith(
          squash: 0.88,
          hipDrop: 12,
          headPitch: 8,
          nearShoulder: 6,
          farShoulder: 6,
          nearElbow: 8,
          farElbow: 8,
        ),
        curve: Curves.easeOut,
      ),
      RefereeKey(
        0.161,
        RefereeStances.celebrate.copyWith(
          lift: 26,
          squash: 1.09,
          nearShoulder: 172,
          farShoulder: 172,
        ),
        curve: Curves.easeOutQuint,
      ),
      RefereeKey(
        0.236,
        RefereeStances.celebrate.copyWith(
          lift: 0,
          squash: 0.9,
          nearShoulder: 156,
          farShoulder: 156,
        ),
        curve: Curves.easeIn,
      ),
      RefereeKey(
        0.31,
        RefereeStances.celebrate.copyWith(lift: 9, squash: 1.05),
        curve: Curves.easeOut,
      ),
      RefereeKey(
        0.528,
        RefereeStances.celebrate.copyWith(lift: 0, squash: 0.96),
        curve: Curves.easeIn,
      ),
      RefereeKey(0.651, RefereeStances.celebrate, curve: Curves.easeOutBack),
      RefereeKey(1, RefereeStances.celebrate, curve: Curves.easeOut),
    ],
  );

  /// He flinches, turns away, covers his eyes, and sighs. The sigh is the only
  /// slow segment in the whole set, which is what makes it read as defeat
  /// rather than as another reaction.
  static final RefereeClip defeat = RefereeClip(
    reaction: RefereeReaction.defeat,
    duration: const Duration(milliseconds: 2800),
    stance: RefereeStances.defeat,
    breathSeconds: 4.4,
    keys: <RefereeKey>[
      const RefereeKey(0, RefereeStances.idle),
      RefereeKey(
        0.062,
        RefereeStances.idle.copyWith(eyeOpen: 1.2, browRaise: 0.7, lift: 1),
        curve: Curves.easeOut,
      ),
      RefereeKey(
        0.211,
        RefereeStances.defeat.copyWith(
          nearShoulder: 40,
          nearElbow: 110,
          headTurn: -12,
          headPitch: 8,
        ),
        curve: Curves.easeInOut,
      ),
      RefereeKey(
        0.546,
        RefereeStances.defeat.copyWith(hipDrop: 12, spineBend: 11),
        curve: Curves.easeInOut,
      ),
      RefereeKey(0.82, RefereeStances.defeat, curve: Curves.easeOutCubic),
      RefereeKey(1, RefereeStances.defeat, curve: Curves.easeOut),
    ],
  );

  static final RefereeClip thinking = RefereeClip(
    reaction: RefereeReaction.thinking,
    duration: const Duration(milliseconds: 900),
    stance: RefereeStances.thinking,
    breathSeconds: 3.8,
    keys: <RefereeKey>[
      const RefereeKey(0, RefereeStances.idle),
      RefereeKey(
        0.42,
        RefereeStances.thinking.copyWith(nearShoulder: 88, nearElbow: 200),
        curve: Curves.easeOutCubic,
      ),
      RefereeKey(0.62, RefereeStances.thinking, curve: Curves.easeOutBack),
      RefereeKey(1, RefereeStances.thinking, curve: Curves.easeOut),
    ],
  );
}

/// The breath layer, added on top of whatever pose the clip has settled into.
///
/// Breathing is not a pulse: the chest rises over roughly 40% of the cycle and
/// falls over the rest, the shoulders follow the chest late, and the head
/// follows the chest later still. One sine on every joint at the same phase is
/// the "mechanical" idle the study warns about, and it is what the old six
/// stills would have become the moment they were animated.
RefereePose breathe(RefereePose base, double seconds, double period) {
  final double phase = (seconds % period) / period;
  final double inhale = math.sin(phase * 2 * math.pi);
  final double shoulder = math.sin((phase - 0.06) * 2 * math.pi);
  final double head = math.sin((phase - 0.12) * 2 * math.pi);
  // A slower weight shift, at 7.2 s, so the two cycles never line up twice the
  // same way and the loop stops being countable.
  final double sway = math.sin(seconds * 2 * math.pi / 7.2);
  return base.copyWith(
    lift: base.lift + 0.42 * inhale,
    squash: base.squash * (1 + 0.002 * inhale),
    spineBend: base.spineBend - 0.28 * inhale,
    nearShoulder: base.nearShoulder + 0.42 * shoulder,
    farShoulder: base.farShoulder + 0.42 * shoulder,
    headPitch: base.headPitch - 0.25 * head,
    headTilt: base.headTilt + 0.25 * sway,
    shift: base.shift + 0.52 * sway,
    whistleSwing: base.whistleSwing + 2.2 * math.sin((phase - 0.2) * 2 * math.pi),
  );
}

/// The blink schedule: 120 ms shut, then 2.6-5.6 s open.
///
/// Deterministic from the clock rather than random, so a frame test at a given
/// time always produces the same picture and a regression is a real change
/// rather than a coin flip.
double blinkAt(double seconds) {
  const double period = 4.1;
  final double phase = seconds % period;
  if (phase < 0.06) {
    return phase / 0.06;
  }
  if (phase < 0.12) {
    return 1 - (phase - 0.06) / 0.06;
  }
  return 0;
}
