import 'package:family_quiz/core/widgets/screen_placeholder.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/frame_assertions.dart';

/// The guard has to fail on the thing it was built for.
///
/// A check that cannot fail is the failure mode this lane hit five times in one
/// night, so the placeholder guard gets a test of its own: a stand-in in the tree,
/// and the guard has to say no and name the type. The name is the whole point -
/// "a placeholder" sends the reader looking, `SkeletonBlock` does not.
void main() {
  testWidgets('the placeholder guard fails on a stand-in and names its type', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Column(children: <Widget>[SkeletonBlock(label: 'probe')]),
      ),
    );
    expect(
      () => expectNoPlaceholder(tester),
      throwsA(
        predicate<Object>(
          (Object error) => error.toString().contains('SkeletonBlock'),
          'a failure that names the stand-in type',
        ),
      ),
    );
  });

  testWidgets('the guard passes a screen with no stand-in in it', (WidgetTester tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Column(children: <Widget>[Text('real content')]),
      ),
    );
    expectNoPlaceholder(tester);
  });
}
