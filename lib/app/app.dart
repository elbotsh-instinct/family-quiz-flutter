import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../features/home/home_screen.dart';
import 'app_scope.dart';

/// Root widget: one theme, Arabic locale, RTL from the very top of the tree.
class FamilyQuizApp extends StatelessWidget {
  const FamilyQuizApp({super.key, required this.state});

  final AppState state;

  static const Locale arabic = Locale('ar', 'EG');

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: AppStrings.appTitle,
        debugShowCheckedModeBanner: false,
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
        home: const HomeScreen(),
      ),
    );
  }
}
