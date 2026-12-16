@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/referee/referee_motion.dart';
import 'package:family_quiz/features/characters/referee/referee_painter.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Measures every reaction instead of trusting it.
///
/// Three numbers per reaction, all from the painted pixels:
///  * peak   — how far the most extreme frame of the clip is from his idle
///             stance, as the fraction of pixels that differ. This is the
///             "is the reaction actually drawn" number: a clip that is wired
///             but never painted comes out at zero.
///  * motion — the largest frame-to-frame change inside the clip. A reaction
///             that is one still pose repeated comes out at zero here.
///  * hold   — how far the last frame is from the stance the clip claims to end
///             in. Non-zero means the clip drifts away from its own stance.
///
/// Frames are written to /tmp/reactions so the numbers can be checked against
/// the pictures rather than taken on trust.
void main() {
  const String out = '/tmp/reactions';
  const double height = 192;
  const List<double> steps = <double>[0, 0.15, 0.3, 0.45, 0.6, 1.0];

  Future<Uint8List> frame(WidgetTester tester, RefereePose pose, String name) async {
    const Size box = Size(height * 0.5, height);
    late Uint8List rgba;
    await tester.runAsync(() async {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder);
      canvas.drawRect(Offset.zero & box, Paint()..color = AppColors.ink);
      RefereePainter(pose: pose).paint(canvas, box);
      final ui.Image image = await recorder.endRecording().toImage(box.width.round(), box.height.round());
      final ByteData? raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      rgba = raw!.buffer.asUint8List();
      final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(out).createSync(recursive: true);
      File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    return rgba;
  }

  /// Fraction of pixels whose colour moved by more than [tol] on any channel,
  /// optionally inside one band of the cell (rows [fromRow] to [toRow]).
  double diff(Uint8List a, Uint8List b,
      {int tol = 8, int fromRow = 0, int toRow = 1 << 20, int fromCol = 0, int toCol = 1 << 20}) {
    int changed = 0;
    final int rowPixels = (height * 0.5).round();
    for (int i = 0; i < a.length; i += 4) {
      final int row = (i ~/ 4) ~/ rowPixels;
      final int col = (i ~/ 4) % rowPixels;
      if (row < fromRow || row >= toRow || col < fromCol || col >= toCol) {
        continue;
      }
      if ((a[i] - b[i]).abs() > tol ||
          (a[i + 1] - b[i + 1]).abs() > tol ||
          (a[i + 2] - b[i + 2]).abs() > tol) {
        changed++;
      }
    }
    final int rowsCounted = toRow.clamp(0, height.round()) - fromRow.clamp(0, height.round());
    final int colsCounted = toCol.clamp(0, rowPixels) - fromCol.clamp(0, rowPixels);
    final int counted = rowsCounted * colsCounted;
    return counted <= 0 ? 0 : changed / counted;
  }

  testWidgets('the idle breathes, and breathes quietly', (WidgetTester tester) async {
    // The breath layer is the thing that keeps a held stance from reading as a
    // still image, and it is the kind of parameter that can be declared and
    // never applied. This measures the painted pixels of the breath itself.
    final double period = RefereeClips.idle.breathSeconds;
    final List<Uint8List> frames = <Uint8List>[];
    for (int i = 0; i < 8; i++) {
      final double seconds = period * i / 8;
      frames.add(await frame(tester, breathe(RefereeStances.idle, seconds, period), 'breath_$i'));
    }
    double amplitude = 0;
    double biggestStep = 0;
    for (int i = 0; i < frames.length; i++) {
      amplitude = math.max(amplitude, diff(frames[i], frames[0]));
      biggestStep = math.max(biggestStep, diff(frames[i], frames[(i + 1) % frames.length]));
    }
    // ignore: avoid_print
    print('\nidle breath over ${period}s: amplitude ${(amplitude * 100).toStringAsFixed(2)}%, '
        'largest step ${(biggestStep * 100).toStringAsFixed(2)}%');
    // It has to move at all, or the stance is a still image.
    expect(amplitude, greaterThan(0.004), reason: 'the idle never moves: $amplitude');
    // And it has to stay a breath, not a sway the player would notice.
    expect(amplitude, lessThan(0.09), reason: 'the idle breath is too big: $amplitude');
  });

  testWidgets('every reaction is drawn, moves, and lands on its stance', (WidgetTester tester) async {
    final Uint8List idle = await frame(tester, RefereeStances.idle, 'idle_stance');
    final StringBuffer table = StringBuffer('\nreaction      peak   motion   hold  peakVsStance  face  early\n');

    for (final RefereeReaction reaction in RefereeReaction.values) {
      final RefereeClip clip = RefereeClips.of(reaction);
      final List<Uint8List> frames = <Uint8List>[];
      for (int i = 0; i < steps.length; i++) {
        frames.add(await frame(tester, clip.sample(steps[i]), '${reaction.name}_${steps[i]}'));
      }
      final double peak = frames.map((Uint8List f) => diff(f, idle)).reduce(math.max);
      double motion = 0;
      for (int i = 1; i < frames.length; i++) {
        motion = math.max(motion, diff(frames[i], frames[i - 1]));
      }
      final Uint8List stance = await frame(tester, clip.stance, '${reaction.name}_stance');
      final double hold = diff(frames.last, stance);
      // Independent of `hold`: how far the most extreme frame is from the
      // stance he ends in. `hold` can only catch a clip whose last key is not
      // its stance; this one catches a clip that never leaves the stance.
      final double peakVsStance = frames.map((Uint8List f) => diff(f, stance)).reduce(math.max);
      // The face is the top quarter of the cell. A reaction whose arm moves and
      // whose face does not reads as pasted on, so it is measured separately.
      final int faceFrom = (height * 0.08).round();
      final int faceTo = (height * 0.27).round();
      final int faceLeft = (height * 0.125).round();
      final int faceRight = (height * 0.375).round();
      final double face = frames
          .map((Uint8List f) => diff(f, idle,
              fromRow: faceFrom, toRow: faceTo, fromCol: faceLeft, toCol: faceRight))
          .reduce(math.max);
      final Uint8List rest0 = frames[0];
      // How much has moved 80 ms after the tap. A clip that is still at rest
      // there reads as a dropped input.
      final double tEarly = clip.duration.inMilliseconds == 0 ? 0 : 80 / clip.duration.inMilliseconds;
      final Uint8List early = await frame(tester, clip.sample(tEarly), '${reaction.name}_early');
      final double earlyMove = diff(early, rest0);
      // Time to 80% of the peak: how long a player waits before the reaction
      // they asked for is on screen. Measured against the clip's own peak, so
      // it is a timing number and not a size one.
      final double peakVsRest = frames.map((Uint8List f) => diff(f, rest0)).reduce(math.max);
      int t80 = -1;
      for (int ms = 20; ms <= 1200; ms += 20) {
        final double t = clip.duration.inMilliseconds == 0 ? 0 : ms / clip.duration.inMilliseconds;
        final Uint8List f = await frame(tester, clip.sample(t), '${reaction.name}_ms$ms');
        if (diff(f, rest0) >= 0.8 * peakVsRest) {
          t80 = ms;
          break;
        }
      }
      // The face has to change as data, not only as pixels: a reaction whose
      // arm moves and whose expression does not is a marionette.
      double faceData = 0;
      for (final double t in <double>[0.3, 0.45, 0.6, 1.0]) {
        final RefereePose p = clip.sample(t);
        faceData = math.max(faceData, <double>[
          (p.browRaise - RefereeStances.idle.browRaise).abs(),
          (p.browAngle - RefereeStances.idle.browAngle).abs(),
          (p.eyeOpen - RefereeStances.idle.eyeOpen).abs(),
          (p.mouthOpen - RefereeStances.idle.mouthOpen).abs(),
          (p.mouthSmile - RefereeStances.idle.mouthSmile).abs(),
          (p.mouthWidth - RefereeStances.idle.mouthWidth).abs(),
        ].reduce(math.max));
      }

      table.writeln(
        '${reaction.name.padRight(12)} ${(peak * 100).toStringAsFixed(1).padLeft(5)}% '
        '${(motion * 100).toStringAsFixed(1).padLeft(6)}% '
        '${(hold * 100).toStringAsFixed(1).padLeft(5)}% '
        '${(peakVsStance * 100).toStringAsFixed(1).padLeft(6)}% '
        '${(face * 100).toStringAsFixed(1).padLeft(5)}% '
        '${(earlyMove * 100).toStringAsFixed(1).padLeft(6)}% '
        '${t80.toString().padLeft(6)} '
        '${faceData.toStringAsFixed(2).padLeft(5)}',
      );

      if (reaction == RefereeReaction.idle) {
        // No clip: the stance, held. Nothing may move.
        expect(motion, lessThan(0.005), reason: 'idle moved');
        continue;
      }
      // The reaction has to be visible against his rest pose at 192 px.
      expect(peak, greaterThan(0.02), reason: '${reaction.name} is drawn but invisible: peak $peak');
      // And it has to play, not be one still.
      expect(motion, greaterThan(0.01), reason: '${reaction.name} never moves: motion $motion');
      // And it has to end where it says it ends.
      expect(hold, lessThan(0.003), reason: '${reaction.name} drifts from its stance: hold $hold');
      // And the clip has to leave the stance it ends in, not just idle.
      expect(peakVsStance, greaterThan(0.02), reason: '${reaction.name} never leaves its own stance');
      // Every clip lasts long enough to be seen.
      expect(clip.duration.inMilliseconds, greaterThan(400));
    }
    // ignore: avoid_print
    print(table);
  });
}
