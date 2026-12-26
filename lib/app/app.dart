import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/performance/frame_stats.dart';
import 'package:family_quiz/core/settings/settings_scope.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/home/home_screen.dart';
import 'package:family_quiz/features/update/update_controller.dart';

import 'package:material_ui/material_ui.dart';

/// Root widget: one theme, Arabic locale, RTL from the very top of the tree.
class FamilyQuizApp extends StatelessWidget {
  const FamilyQuizApp({super.key, required this.state, this.seatStore, this.updates});

  final AppState state;

  /// Where a seat's character is kept. Null means the app's own file store;
  /// tests pass one in memory.
  final SeatStore? seatStore;

  /// The update row's controller, for tests. Null means the real one.
  final UpdateController? updates;

  static const Locale arabic = Locale('ar', 'EG');

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      controller: state.settingsController,
      child: AppScope(
        state: state,
        child: MaterialApp(
        title: AppStrings.appTitle,
        debugShowCheckedModeBanner: false,
        // Labels every frame with the screen that produced it, from the route
        // the app is already on. No screen reports itself and no screen changes
        // what it does.
        navigatorObservers: <NavigatorObserver>[FrameLabelObserver()],
        theme: AppTheme.dark(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        locale: arabic,
        supportedLocales: const <Locale>[arabic, Locale('ar')],
        // Material + Cupertino + widgets delegates in one list; Arabic is
        // supported by all three. Comes from material_ui so nothing here
        // depends on the deprecated flutter_localizations surface.
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Forced at the root as well as by the locale, so no third-party widget
        // can flip the app into LTR by guessing from an English string.
        builder: (BuildContext context, Widget? child) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery.withClampedTextScaling(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.6,
              child: child ?? const SizedBox.shrink(),
            ),
          );
        },
          home: HomeScreen(seatStore: seatStore, updates: updates),
        ),
      ),
    );
  }
}
