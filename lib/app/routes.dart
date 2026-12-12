import 'package:material_ui/material_ui.dart';

import '../core/modes/game_mode.dart';
import '../core/widgets/mode_host.dart';

/// Navigation between the home screen and a mode.
///
/// Modes never push the home↔mode route themselves; they call [openMode].
/// System back (Android gesture / button) pops to home for free because the mode
/// lives on a normal route.
abstract final class AppRoutes {
  static Route<void> modeRoute(GameMode mode) {
    return MaterialPageRoute<void>(
      settings: RouteSettings(name: '/mode/${mode.id}'),
      builder: (BuildContext context) => ModeHost(mode: mode),
    );
  }

  static Future<void> openMode(BuildContext context, GameMode mode) {
    if (!mode.isReady) {
      return Future<void>.value();
    }
    return Navigator.of(context).push<void>(modeRoute(mode));
  }
}
