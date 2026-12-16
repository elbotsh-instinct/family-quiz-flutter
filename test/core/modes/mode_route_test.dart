import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A mode that says nothing about its entrance.
class _PlainMode extends GameMode {
  @override
  String get id => 'plain';
  @override
  String get title => 'عادي';
  @override
  String get subtitle => 'بلا باب';
  @override
  String get description => 'بلا باب';
  @override
  IconData get icon => Icons.circle;
  @override
  ModeAccent get accent => ModeAccent.brass;
  @override
  Widget build(BuildContext context) => const Text('plain screen');
}

/// A mode that brings its own route.
class _OwnRouteMode extends _PlainMode {
  @override
  String get id => 'own';
  @override
  Widget build(BuildContext context) => const Text('own screen');
  @override
  Route<void>? route(BuildContext context) => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (BuildContext context, Animation<double> a, Animation<double> b) =>
        Scaffold(body: build(context)),
  );
}

/// A mode that is its own set: no app bar over it.
class _FullBleedMode extends _PlainMode {
  @override
  String get id => 'full';
  @override
  Widget build(BuildContext context) => const Text('studio');
  @override
  bool get showsModeBar => false;
}

void main() {
  testWidgets('a mode keeps the app top bar, and its way back', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => AppRoutes.openMode(context, _PlainMode()),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // The subtitle is drawn by the bar and by nothing else, so it is the bar.
    expect(find.text('بلا باب'), findsOneWidget);
  });

  testWidgets('a mode that is its own set opens without it', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => AppRoutes.openMode(context, _FullBleedMode()),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('studio'), findsOneWidget);
    expect(find.text('بلا باب'), findsNothing, reason: 'the app bar is over the set');
  });

  testWidgets('a mode with no route opens on the default push', (WidgetTester tester) async {
    final _PlainMode mode = _PlainMode();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => AppRoutes.openMode(context, mode),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // The fallback is unchanged: the plain mode still lands on a material push,
    // which is what every mode used before the hook existed.
    expect(find.text('plain screen'), findsOneWidget);
    final ModalRoute<dynamic>? pushed = ModalRoute.of(tester.element(find.text('plain screen')));
    expect(pushed, isA<MaterialPageRoute<void>>());
    expect(pushed!.settings.name, '/mode/plain');
  });

  testWidgets('a mode that brings its own route opens on it', (WidgetTester tester) async {
    final _OwnRouteMode mode = _OwnRouteMode();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => AppRoutes.openMode(context, mode),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('own screen'), findsOneWidget);
    final ModalRoute<dynamic>? pushed = ModalRoute.of(tester.element(find.text('own screen')));
    expect(pushed, isA<PageRouteBuilder<void>>());
    expect(pushed, isNot(isA<MaterialPageRoute<void>>()));
  });
}
