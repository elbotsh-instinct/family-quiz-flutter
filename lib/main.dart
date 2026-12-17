import 'dart:async';

import 'package:family_quiz/app/app.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/performance/frame_stats.dart';
import 'package:family_quiz/core/settings/settings_controller.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A content pack that is already on disk is used; one that is not means the
  // bundled game. Nothing here reaches the network, so boot cannot hang on it.
  // The switches are read once, before the first frame, so the app never plays a
  // cue the person muted last week.
  await SettingsController.instance.load();
  final ContentPackStore? contentStore = await openContentStore();
  final AppState state = await AppBootstrap.run(
    pack: await findInstalledPack(contentStore),
    store: contentStore,
  );
  // Warm the sound service once, at the one place every launch passes through,
  // so the first cue in any screen is the bundled file and not the system
  // click. Not awaited and never throwing: boot must not wait on audio, and a
  // platform without it is a quiet cue, not a failed start.
  unawaited(
    SoundService.instance.prepare().catchError((Object error) {
      debugPrint('sound: prepare failed ($error)');
    }),
  );
  // The frame meter runs from the first frame: the family's own phone is the
  // only instrument that can answer "is it smooth", and this is what reads it.
  FrameStats.instance.start();
  runApp(FamilyQuizApp(state: state));
}
