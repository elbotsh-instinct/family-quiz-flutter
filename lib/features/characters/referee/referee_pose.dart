import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:material_ui/material_ui.dart';

/// What the referee is doing, as the drawing understands it.
///
/// This is deliberately not [CharacterBeat]. The beat is what the *game* is
/// doing (a question is open, a verdict landed); a reaction is what the *man*
/// does about it. One beat can be played by more than one reaction, and the
/// two reactions a player sees at the end of a night - the winner's celebration
/// and the loser's slump - are not beats at all, they are the whole game
/// finishing. Keeping them apart means the screens stay on the beat vocabulary
/// they already use and the extra two reactions are a parameter, not a new
/// enum value on every character in the cast.
enum RefereeReaction {
  /// Standing, breathing, holding his card low. The default.
  idle('ترحيب'),

  /// A question is open and somebody is choosing: he leans in and offers the
  /// floor, one palm out.
  listening('تقديم السؤال'),

  /// The answer is locked and the room is holding its breath. This is the
  /// near-miss beat: weight forward, eyes wide, card half raised, "wait for
  /// it". It has to be readable as *suspense* in a still frame, so the
  /// silhouette is a lean, not a gesture.
  locked('لحظة الحسم'),

  /// The verdict was right: the green card goes up.
  correct('إجابة صح'),

  /// The verdict was wrong: the red card comes down and he shakes his head.
  wrong('إجابة غلط'),

  /// The game was won. Bigger than [correct] on every axis: both arms, both
  /// feet off the floor, and a second bounce.
  celebrate('فوز'),

  /// The game was lost. He turns away and covers his eyes: the only reaction
  /// that leaves his face, which is what makes it unmistakable at a glance.
  defeat('خسارة'),

  /// The spare pose: chin in hand, eyes up, card behind his back.
  thinking('تفكير'),

  /// The clock ran out and nobody answered. Palms up, shoulders up, chin up:
  /// the only reaction whose silhouette is open at both hands, which is what
  /// separates it from [wrong] (head down, shoulders dropped) at 115 px.
  timeout('انتهى الوقت'),

  /// The other team took the points. One arm out and across the room, the card
  /// already up in the other hand, the whole body leaning that way: the only
  /// reaction that points away from the player.
  steal('سرقة');

  const RefereeReaction(this.label);

  /// Arabic name, for the lab screen and for whoever reviews the reactions.
  final String label;

  /// The reaction a game beat is played with.
  ///
  /// `hype` is the locked beat (the millionaire screen returns it while the
  /// answer is sealed), so it maps to [locked] rather than to a celebration:
  /// a host who celebrates before the reveal has given the answer away.
  static RefereeReaction forBeat(CharacterBeat beat) {
    return switch (beat) {
      CharacterBeat.waiting => RefereeReaction.idle,
      CharacterBeat.tension => RefereeReaction.listening,
      CharacterBeat.hype => RefereeReaction.locked,
      CharacterBeat.win => RefereeReaction.correct,
      CharacterBeat.loss => RefereeReaction.wrong,
      CharacterBeat.alternate => RefereeReaction.thinking,
    };
  }
}

/// One complete drawing of the referee: every number the painter reads.
///
/// All angles are degrees, all lengths are design units in the 384 x 768 cell
/// the rest of the cast is drawn in, so a pose means the same thing at 112 px
/// and at 500 px. Positive angles are clockwise on screen, which is the
/// direction a limb swings when it comes forward on the viewer's left.
@immutable
class RefereePose {
  const RefereePose({
    this.lean = 0,
    this.lift = 0,
    this.shift = 0,
    this.squash = 1,
    this.spineBend = 0,
    this.hipDrop = 0,
    this.headPitch = 0,
    this.headTilt = 0,
    this.headTurn = 0,
    this.nearShoulder = 11,
    this.nearElbow = 12,
    this.nearWrist = 0,
    this.farShoulder = 13,
    this.farElbow = 26,
    this.farWrist = 0,
    this.nearHip = 6,
    this.nearKnee = 5,
    this.farHip = 8,
    this.farKnee = 3,
    this.nearFootLift = 0,
    this.farFootLift = 0,
    this.nearFootAngle = 0,
    this.farFootAngle = 0,
    this.browRaise = 0,
    this.browAngle = 0,
    this.eyeOpen = 1,
    this.blink = 0,
    this.lookX = 0,
    this.lookY = 0,
    this.mouthOpen = 0,
    this.mouthSmile = 0.25,
    this.mouthWidth = 1,
    this.cardShow = 0.55,
    this.cardRed = 0,
    this.cardAngle = -18,
    this.cardReach = 0,
    this.whistleSwing = 0,
  });

  // ---- whole body -------------------------------------------------------

  /// Lean of the whole figure about the feet. Positive tips toward the viewer's
  /// right.
  final double lean;

  /// How far the figure is off the floor, in design units. A jump is this
  /// number, and it is what the feet-lift values are measured against.
  final double lift;

  /// Sideways shift of the pelvis, for a weight shift or a shuffle.
  final double shift;

  /// 1 is the drawn height. Under 1 the body is squashed (a landing), over 1 it
  /// is stretched (a leap). The painter scales about the feet, so he never
  /// floats when he squashes.
  final double squash;

  /// Forward bend of the spine at the waist. Positive leans the chest toward
  /// the viewer's left, which is the side the light comes from.
  final double spineBend;

  /// How far the pelvis sinks. Anticipation and defeat both use it, in opposite
  /// directions of mood.
  final double hipDrop;

  // ---- head -------------------------------------------------------------

  /// Positive drops the chin.
  final double headPitch;

  /// Positive tips the head toward his far shoulder.
  final double headTilt;

  /// Positive turns his face toward his far side.
  final double headTurn;

  // ---- arms (near = the viewer's left, the side the light hits) ---------

  final double nearShoulder;
  final double nearElbow;
  final double nearWrist;
  final double farShoulder;
  final double farElbow;
  final double farWrist;

  // ---- legs -------------------------------------------------------------

  final double nearHip;
  final double nearKnee;
  final double farHip;
  final double farKnee;
  final double nearFootLift;
  final double farFootLift;
  final double nearFootAngle;
  final double farFootAngle;

  // ---- face -------------------------------------------------------------

  /// -1 lowers the brows, 1 lifts them.
  final double browRaise;

  /// -1 is angry (inner ends down), 1 is worried (inner ends up).
  final double browAngle;

  /// 0 shut, 1 wide.
  final double eyeOpen;

  /// 0 open, 1 shut. Separate from [eyeOpen] because a blink is a wipe, not a
  /// squint, and it has to be able to land on any expression.
  final double blink;

  final double lookX;
  final double lookY;
  final double mouthOpen;

  /// -1 is a frown, 1 a wide grin.
  final double mouthSmile;

  /// 1 is his resting mouth width; the grin widens it, the frown narrows it.
  final double mouthWidth;

  // ---- props ------------------------------------------------------------

  /// 0 the card is out of sight, 1 it is fully presented.
  final double cardShow;

  /// 0 green (صح), 1 red (غلط). The card turns over between the two.
  final double cardRed;

  final double cardAngle;

  /// How far up the card hand is carried, 0 at the hip, 1 at chest height.
  final double cardReach;

  /// The whistle on its cord, swinging as the body moves.
  final double whistleSwing;

  RefereePose copyWith({
    double? lean,
    double? lift,
    double? shift,
    double? squash,
    double? spineBend,
    double? hipDrop,
    double? headPitch,
    double? headTilt,
    double? headTurn,
    double? nearShoulder,
    double? nearElbow,
    double? nearWrist,
    double? farShoulder,
    double? farElbow,
    double? farWrist,
    double? nearHip,
    double? nearKnee,
    double? farHip,
    double? farKnee,
    double? nearFootLift,
    double? farFootLift,
    double? nearFootAngle,
    double? farFootAngle,
    double? browRaise,
    double? browAngle,
    double? eyeOpen,
    double? blink,
    double? lookX,
    double? lookY,
    double? mouthOpen,
    double? mouthSmile,
    double? mouthWidth,
    double? cardShow,
    double? cardRed,
    double? cardAngle,
    double? cardReach,
    double? whistleSwing,
  }) {
    return RefereePose(
      lean: lean ?? this.lean,
      lift: lift ?? this.lift,
      shift: shift ?? this.shift,
      squash: squash ?? this.squash,
      spineBend: spineBend ?? this.spineBend,
      hipDrop: hipDrop ?? this.hipDrop,
      headPitch: headPitch ?? this.headPitch,
      headTilt: headTilt ?? this.headTilt,
      headTurn: headTurn ?? this.headTurn,
      nearShoulder: nearShoulder ?? this.nearShoulder,
      nearElbow: nearElbow ?? this.nearElbow,
      nearWrist: nearWrist ?? this.nearWrist,
      farShoulder: farShoulder ?? this.farShoulder,
      farElbow: farElbow ?? this.farElbow,
      farWrist: farWrist ?? this.farWrist,
      nearHip: nearHip ?? this.nearHip,
      nearKnee: nearKnee ?? this.nearKnee,
      farHip: farHip ?? this.farHip,
      farKnee: farKnee ?? this.farKnee,
      nearFootLift: nearFootLift ?? this.nearFootLift,
      farFootLift: farFootLift ?? this.farFootLift,
      nearFootAngle: nearFootAngle ?? this.nearFootAngle,
      farFootAngle: farFootAngle ?? this.farFootAngle,
      browRaise: browRaise ?? this.browRaise,
      browAngle: browAngle ?? this.browAngle,
      eyeOpen: eyeOpen ?? this.eyeOpen,
      blink: blink ?? this.blink,
      lookX: lookX ?? this.lookX,
      lookY: lookY ?? this.lookY,
      mouthOpen: mouthOpen ?? this.mouthOpen,
      mouthSmile: mouthSmile ?? this.mouthSmile,
      mouthWidth: mouthWidth ?? this.mouthWidth,
      cardShow: cardShow ?? this.cardShow,
      cardRed: cardRed ?? this.cardRed,
      cardAngle: cardAngle ?? this.cardAngle,
      cardReach: cardReach ?? this.cardReach,
      whistleSwing: whistleSwing ?? this.whistleSwing,
    );
  }

  /// The pose part of the way from [a] to [b].
  ///
  /// Hand-written rather than reflective: this runs once a frame, and a pose
  /// that silently failed to lerp one field would show up as a limb that snaps
  /// while everything else eases, which is exactly the bug that reads as
  /// "cheap" and is hard to name.
  static RefereePose lerp(RefereePose a, RefereePose b, double t) {
    double l(double from, double to) => from + (to - from) * t;
    return RefereePose(
      lean: l(a.lean, b.lean),
      lift: l(a.lift, b.lift),
      shift: l(a.shift, b.shift),
      squash: l(a.squash, b.squash),
      spineBend: l(a.spineBend, b.spineBend),
      hipDrop: l(a.hipDrop, b.hipDrop),
      headPitch: l(a.headPitch, b.headPitch),
      headTilt: l(a.headTilt, b.headTilt),
      headTurn: l(a.headTurn, b.headTurn),
      nearShoulder: l(a.nearShoulder, b.nearShoulder),
      nearElbow: l(a.nearElbow, b.nearElbow),
      nearWrist: l(a.nearWrist, b.nearWrist),
      farShoulder: l(a.farShoulder, b.farShoulder),
      farElbow: l(a.farElbow, b.farElbow),
      farWrist: l(a.farWrist, b.farWrist),
      nearHip: l(a.nearHip, b.nearHip),
      nearKnee: l(a.nearKnee, b.nearKnee),
      farHip: l(a.farHip, b.farHip),
      farKnee: l(a.farKnee, b.farKnee),
      nearFootLift: l(a.nearFootLift, b.nearFootLift),
      farFootLift: l(a.farFootLift, b.farFootLift),
      nearFootAngle: l(a.nearFootAngle, b.nearFootAngle),
      farFootAngle: l(a.farFootAngle, b.farFootAngle),
      browRaise: l(a.browRaise, b.browRaise),
      browAngle: l(a.browAngle, b.browAngle),
      eyeOpen: l(a.eyeOpen, b.eyeOpen),
      blink: l(a.blink, b.blink),
      lookX: l(a.lookX, b.lookX),
      lookY: l(a.lookY, b.lookY),
      mouthOpen: l(a.mouthOpen, b.mouthOpen),
      mouthSmile: l(a.mouthSmile, b.mouthSmile),
      mouthWidth: l(a.mouthWidth, b.mouthWidth),
      cardShow: l(a.cardShow, b.cardShow),
      cardRed: l(a.cardRed, b.cardRed),
      cardAngle: l(a.cardAngle, b.cardAngle),
      cardReach: l(a.cardReach, b.cardReach),
      whistleSwing: l(a.whistleSwing, b.whistleSwing),
    );
  }

  /// Adds [add] on top of this pose. Used by the breathing layer, which is
  /// always a small offset on the pose the reaction has settled into.
  RefereePose plus(RefereePose add) => copyWith(
        lean: lean + add.lean,
        lift: lift + add.lift,
        shift: shift + add.shift,
        squash: squash * add.squash,
        spineBend: spineBend + add.spineBend,
        hipDrop: hipDrop + add.hipDrop,
        headPitch: headPitch + add.headPitch,
        headTilt: headTilt + add.headTilt,
        headTurn: headTurn + add.headTurn,
        nearShoulder: nearShoulder + add.nearShoulder,
        nearElbow: nearElbow + add.nearElbow,
        nearWrist: nearWrist + add.nearWrist,
        farShoulder: farShoulder + add.farShoulder,
        farElbow: farElbow + add.farElbow,
        farWrist: farWrist + add.farWrist,
        nearHip: nearHip + add.nearHip,
        nearKnee: nearKnee + add.nearKnee,
        farHip: farHip + add.farHip,
        farKnee: farKnee + add.farKnee,
        nearFootLift: nearFootLift + add.nearFootLift,
        farFootLift: farFootLift + add.farFootLift,
        nearFootAngle: nearFootAngle + add.nearFootAngle,
        farFootAngle: farFootAngle + add.farFootAngle,
        browRaise: browRaise + add.browRaise,
        browAngle: browAngle + add.browAngle,
        eyeOpen: eyeOpen + add.eyeOpen,
        blink: blink + add.blink,
        lookX: lookX + add.lookX,
        lookY: lookY + add.lookY,
        mouthOpen: mouthOpen + add.mouthOpen,
        mouthSmile: mouthSmile + add.mouthSmile,
        mouthWidth: mouthWidth + add.mouthWidth,
        cardShow: cardShow + add.cardShow,
        cardRed: cardRed + add.cardRed,
        cardAngle: cardAngle + add.cardAngle,
        cardReach: cardReach + add.cardReach,
        whistleSwing: whistleSwing + add.whistleSwing,
      );
}
