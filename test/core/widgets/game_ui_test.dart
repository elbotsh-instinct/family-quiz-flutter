import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/widgets/game_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The floor, held. 2A measured eleven character-pick targets at 39 px tall and
/// none under 44 at 130 % text; this is the test that stops that coming back.
Future<void> _pump(WidgetTester tester, Widget child, {double textScale = 1.0}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('a hit floor is never smaller than the floor, at any text size', (WidgetTester tester) async {
    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      await _pump(
        tester,
        HitFloor(
          onTap: () {},
          child: const Text('ب'),
        ),
        textScale: scale,
      );
      final Size size = tester.getSize(find.byType(InkWell));
      expect(size.height, greaterThanOrEqualTo(kMinTapTarget), reason: 'at $scale');
      expect(size.width, greaterThanOrEqualTo(kMinTapTarget), reason: 'at $scale');
    }
  });

  testWidgets('a game button keeps its height whether or not it can be pressed', (
    WidgetTester tester,
  ) async {
    await _pump(tester, GameButton(label: 'يلا نبدأ', onPressed: () {}));
    final double enabled = tester.getSize(find.byType(GameButton)).height;
    await _pump(tester, const GameButton(label: 'يلا نبدأ', onPressed: null));
    final double disabled = tester.getSize(find.byType(GameButton)).height;
    expect(enabled, greaterThanOrEqualTo(kMinTapTarget));
    expect(disabled, enabled, reason: 'a disabled button must not move the layout');
  });

  testWidgets('a button says what it is doing', (WidgetTester tester) async {
    await _pump(tester, GameButton(label: 'حفظ', onPressed: () {}, status: GameButtonStatus.loading));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('حفظ'), findsNothing, reason: 'loading replaces the label, not sits beside it');

    await _pump(tester, GameButton(label: 'صح', onPressed: () {}, status: GameButtonStatus.success));
    expect(find.text('صح'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a disabled button cannot be tapped', (WidgetTester tester) async {
    int taps = 0;
    await _pump(tester, const GameButton(label: 'مقفول', onPressed: null));
    await tester.tap(find.byType(GameButton), warnIfMissed: false);
    expect(taps, 0);
    await _pump(tester, GameButton(label: 'مفتوح', onPressed: () => taps++));
    await tester.tap(find.byType(GameButton));
    expect(taps, 1);
  });

  testWidgets('a section header draws its title and its trailing action', (WidgetTester tester) async {
    await _pump(
      tester,
      const SectionHeader(title: 'اختر الطور', trailing: Icon(Icons.settings_rounded)),
    );
    expect(find.text('اختر الطور'), findsOneWidget);
    expect(find.byIcon(Icons.settings_rounded), findsOneWidget);
  });
}
