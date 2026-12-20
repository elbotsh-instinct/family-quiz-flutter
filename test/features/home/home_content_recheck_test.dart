import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/home/home_screen.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// Coming back to the app is the one moment a failed launch check can become a
/// success: the phone was in a pocket or offline when the launch ran. The retry
/// must not hammer the manifest either, so a failure retries at once and a
/// success waits.
void main() {
  late AppState state;
  late Directory root;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  setUp(() {
    root = Directory.systemTemp.createTempSync('content-recheck');
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  Widget homeWith(ContentUpdater content) {
    return AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.dark(),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: AppColors.ink,
          body: WarmBackground(
            child: SafeArea(
              child: HomeScreen(
                seatStore: MemorySeatStore(),
                resumeStore: MemoryQuizResumeStore(),
                content: content,
              ),
            ),
          ),
        ),
      ),
    );
  }

  ContentUpdater updaterWith(_CountingFetcher fetcher) => ContentUpdater(
    checker: ContentChecker(
      fetcher: fetcher,
      manifestUrl: Uri.parse('https://example.test/content.json'),
      currentVersion: 'v1',
    ),
    store: ContentPackStore(root: Directory('${root.path}/content'), fetcher: fetcher),
  );

  testWidgets('a failed launch check is retried when the app comes back', (WidgetTester tester) async {
    final _CountingFetcher fetcher = _CountingFetcher();
    final ContentUpdater content = updaterWith(fetcher);
    addTearDown(content.dispose);

    await tester.pumpWidget(homeWith(content));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fetcher.fetches, 1, reason: 'the launch runs one check');
    expect(content.view, isA<UpdateFailed>());

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 100));

    expect(fetcher.fetches, 2, reason: 'a failure is worth retrying at once');
  });

  testWidgets('a check that just succeeded is not repeated on every resume', (WidgetTester tester) async {
    final _CountingFetcher fetcher = _CountingFetcher(
      body: '{"version":"v1","archive":{"url":"https://example.test/p.zip",'
          '"sha256":"${'a' * 64}","bytes":1}}',
    );
    final ContentUpdater content = updaterWith(fetcher);
    addTearDown(content.dispose);

    await tester.pumpWidget(homeWith(content));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fetcher.fetches, 1);
    expect(content.view, isNull);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 100));

    expect(fetcher.fetches, 1, reason: 'ten minutes have not passed');
  });
}

class _CountingFetcher implements ContentFetcher {
  _CountingFetcher({this.body = '{"version":"v2"'});

  final String body;
  int fetches = 0;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    fetches += 1;
    return Uint8List.fromList(utf8.encode(body));
  }
}
