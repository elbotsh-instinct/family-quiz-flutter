@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/referee/referee_motion.dart';
import 'package:family_quiz/features/characters/referee/referee_painter.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Renders the referee to PNG files so the drawing and the motion can be looked
/// at instead of argued about. Writes to /tmp/referee; nothing is committed.
///
/// The frames are the same math the widget runs: the clip's own sample at the
/// same timeline points, with the breath layer at zero so two runs of this file
/// produce identical files.
void main() {
  const String out = '/tmp/referee';

  Future<void> render(
    WidgetTester tester,
    String name,
    RefereePose pose,
    double height, {
    bool silhouette = false,
    bool small = false,
    Color background = AppColors.ink,
  }) async {
    final Size box = Size(height * 0.5, height);
    await tester.runAsync(() async {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder);
      canvas.drawRect(Offset.zero & box, Paint()..color = background);
      RefereePainter(pose: pose, silhouette: silhouette, small: small).paint(canvas, box);
      final ui.Image image = await recorder.endRecording().toImage(box.width.round(), box.height.round());
      final ByteData? bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(out).createSync(recursive: true);
      File('$out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('referee frames', (WidgetTester tester) async {
    const List<double> steps = <double>[0, 0.12, 0.26, 0.42, 0.7, 1];
    for (final RefereeReaction reaction in RefereeReaction.values) {
      final RefereeClip clip = RefereeClips.of(reaction);
      for (int i = 0; i < steps.length; i++) {
        await render(tester, 'f_${reaction.name}_$i', clip.sample(steps[i]), 192);
      }
      // The two sizes that matter: a tablet's 330 and a phone board's 115.
      await render(tester, 'big_${reaction.name}', clip.sample(1), 330);
      await render(tester, 'small_${reaction.name}', clip.sample(1), 115, small: true);
    }
    // The black-fill test, on the stances.
    for (final RefereeReaction reaction in RefereeReaction.values) {
      await render(
        tester,
        'sil_${reaction.name}',
        RefereeClips.of(reaction).sample(1),
        192,
        silhouette: true,
        background: const Color(0xFFCFC7B8),
      );
    }
    expect(File('$out/f_idle_0.png').existsSync(), isTrue);
  });
}
