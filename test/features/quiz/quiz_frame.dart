import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show buildRegistryForTest, testImages;

export '../../support/test_harness.dart' show settleImages;

/// The frame every quiz screen test renders in: the app's real theme, Arabic
/// locale, RTL, the warm room behind it and a safe area. It is the same chrome
/// `ModeHost` gives a mode, so a screen under test lays out exactly as it does
/// in the app.
Widget quizFrame(Widget child, {AppState? state}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('ar', 'EG'),
    supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (BuildContext context, Widget? inner) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: inner ?? const SizedBox.shrink(),
      );
    },
    // A picture question asks the shell where its picture comes from, so the
    // frame provides the real resolver rather than letting the screen guess.
    home: AppScope(
      state: state ?? AppState(registry: buildRegistryForTest(), bank: null, images: testImages),
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: WarmBackground(
          accent: ModeAccent.brass,
          child: SafeArea(child: child),
        ),
      ),
    ),
  );
}

/// Phone viewport at 2x, the size the design is drawn against.
Future<void> useViewport(WidgetTester tester, Size logical) async {
  tester.view.physicalSize = logical * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}
