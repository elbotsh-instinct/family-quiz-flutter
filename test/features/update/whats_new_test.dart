import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_store.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:family_quiz/features/update/whats_new.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// What's New: once, after an install that was proven, from local data, and
/// never again for that version.
const String _shotDir = String.fromEnvironment('SHOT_DIR');

void main() {
  setUpAll(loadTestFonts);
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('whats-new');
  });

  tearDown(() async {
    // A controller can still be finishing a write when the test ends. On Windows
    // that shows up as PathAccessException on a busy directory; here it would be
    // a delete racing a write. The folder is scratch either way.
    for (int attempt = 0; attempt < 3; attempt++) {
      if (!folder.existsSync()) {
        return;
      }
      try {
        folder.deleteSync(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  UpdateStore storeAt() => UpdateStore(file: File('${folder.path}/state.json'));

  UpdateController controllerFor(UpdateStore store, {String current = '0.2.1', int build = 25}) =>
      UpdateController(
        current: AppVersion.parse(current),
        currentBuild: build,
        store: store,
        checker: UpdateChecker(
          fetcher: const _Dead(),
          manifestUrl: Uri.parse('https://example.test/update.json'),
          current: AppVersion.parse(current),
          currentBuild: build,
        ),
        downloader: UpdateDownloader(
          directory: () async => folder,
          open: (Uri _) => const Stream<List<int>>.empty(),
        ),
        installer: const _Installer(),
      );

  Future<UpdateStore> storeAfterAnInstall({String? notes}) async {
    final UpdateStore store = storeAt();
    await store.write(
      UpdateRecord(
        pending: PendingInstall(
          version: AppVersion.parse('0.2.1'),
          build: 25,
          sha256: 'a' * 64,
          requestedAt: DateTime.utc(2026, 12, 17, 1),
          notes: notes,
        ),
      ),
    );
    return store;
  }

  test('the first launch on the new build has the notes, and they are local', () async {
    final UpdateStore store = await storeAfterAnInstall(
      notes: const ReleaseNotes(
        highlights: <String>['شاشة تحديثات جديدة'],
        fixes: <String>['التحميل اللي كان بيقف في النص'],
      ).toJsonString(),
    );
    final UpdateController subject = controllerFor(store);
    addTearDown(subject.dispose);

    await subject.confirmPendingInstall();

    expect(subject.whatsNew, isNotNull);
    expect(subject.whatsNew!.version.toString(), '0.2.1');
    expect(subject.whatsNew!.notes.highlights, contains('شاشة تحديثات جديدة'));
    expect((await store.read()).whatsNew, isNotNull);
  });

  test('dismissing writes it away, and the next launch shows nothing', () async {
    final UpdateStore store = await storeAfterAnInstall(notes: 'حاجات جديدة');
    final UpdateController first = controllerFor(store);
    addTearDown(first.dispose);
    await first.confirmPendingInstall();
    await first.dismissWhatsNew();
    expect(first.whatsNew, isNull);
    expect((await store.read()).whatsNew, isNull);

    final UpdateController second = controllerFor(store);
    addTearDown(second.dispose);
    await second.confirmPendingInstall();
    expect(second.whatsNew, isNull, reason: 'the note came back for the same version');
  });

  test('an install with no notes shows nothing at all', () async {
    final UpdateStore store = await storeAfterAnInstall();
    final UpdateController subject = controllerFor(store);
    addTearDown(subject.dispose);

    await subject.confirmPendingInstall();

    expect(subject.whatsNew, isNull);
  });

  testWidgets('the card names the version, shows the notes and dismisses', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Real files inside a widget test need runAsync: the fake clock a widget
    // test runs on never completes a disk write.
    late UpdateStore store;
    late UpdateController subject;
    await tester.runAsync(() async {
      store = await storeAfterAnInstall(
        notes: const ReleaseNotes(
        welcome: 'نسخة أحسن للعبة، ويلا نلعب',
        highlights: <String>['شاشة تحديثات جديدة'],
        improvements: <String>['سرعة أحسن في المليونير'],
        fixes: <String>['التحميل اللي كان بيقف في النص'],
      ).toJsonString(),
      );
      subject = controllerFor(store);
      await subject.confirmPendingInstall();
    });
    addTearDown(subject.dispose);

    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: AppColors.ink,
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[WhatsNewCard(controller: subject)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('الجديد في النسخة 0.2.1'), findsOneWidget);
    expect(find.textContaining('نسخة أحسن للعبة'), findsOneWidget);
    expect(find.text('أهم الحاجات'), findsOneWidget);
    expect(find.text('تحسينات'), findsOneWidget);
    expect(find.text('إصلاحات'), findsOneWidget);
    expect(find.text('يلا نلعب'), findsOneWidget);

    if (_shotDir.isNotEmpty) {
      final RenderRepaintBoundary boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final ui.Image shot = await boundary.toImage(pixelRatio: 2);
        final ByteData? data = await shot.toByteData(format: ui.ImageByteFormat.png);
        shot.dispose();
        Directory(_shotDir).createSync(recursive: true);
        File('$_shotDir/whats-new.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    await tester.tap(find.text('يلا نلعب'));
    // Fixed pumps, not pumpAndSettle: the card animates its size away and a
    // settle waits for a tree that is on its way out.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('الجديد في النسخة'), findsNothing);
    expect(subject.whatsNew, isNull);
    // The record is written after the card closes, and a widget test's fake
    // clock never advances that write; the persistence is proven by 'dismissing
    // writes it away, and the next launch shows nothing' above, which runs on a
    // real clock.
  });
}

class _Dead implements ContentFetcher {
  const _Dead();

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => Uint8List(0);
}

class _Installer implements ApkInstaller {
  const _Installer();

  @override
  Future<InstallOutcome> install(File apk) async => InstallOutcome.started;
}
