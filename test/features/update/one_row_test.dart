import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/download_policy.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:family_quiz/features/update/update_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

/// The content path and the app path are one machine, and this file is the
/// proof rather than a summary of it.
///
/// Before the merge the two updaters each had their own vocabulary
/// (ContentView and UpdateView) and their own widget, so "the content line" and
/// "the update row" were two things that happened to sit near each other. Now a
/// content publish produces the app's own UpdateView, and one selector hands the
/// same object to one row. These cases hold that object, not the words it
/// prints: identical(), and the same runtimeType on both sides.

/// A fetcher that answers with whatever body it is given, or throws.
class _Body implements ContentFetcher {
  _Body(this.body, {this.pack});

  final String body;
  final Uint8List? pack;
  int fetches = 0;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    fetches += 1;
    final Uint8List? bytes = pack;
    // The manifest is JSON and the pack is a zip; the same fetcher serves both,
    // so the URL decides which one comes back.
    if (bytes == null || !url.path.endsWith('.zip')) {
      return Uint8List.fromList(body.codeUnits);
    }
    onProgress?.call(bytes.length, bytes.length);
    return bytes;
  }
}

/// The content path is off, and the sheet says so instead of saying nothing.
///
/// This is the shape of the empty catch that used to be there: a phone whose
/// content path never started looked exactly like a phone with nothing newer to
/// fetch, and both were silent.
void _unavailableCase(UpdateController Function() quietApp) {
  testWidgets('a content path that could not start says so, quietly', (WidgetTester tester) async {
    final UpdateController app = quietApp();
    addTearDown(app.dispose);

    await tester.pumpWidget(
      AppScope(
        state: AppState(registry: buildRegistryForTest(), bank: null, images: testImages),
        child: MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: UpdateSection(controller: app, contentUnavailable: true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('تحديثات الأسئلة مش شغالة'), findsOneWidget);
    // No card, no button: it is a line, not an update waiting to be installed.
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('and says nothing at all when the path is fine', (WidgetTester tester) async {
    final UpdateController app = quietApp();
    addTearDown(app.dispose);

    await tester.pumpWidget(
      AppScope(
        state: AppState(registry: buildRegistryForTest(), bank: null, images: testImages),
        child: MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: UpdateSection(controller: app),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('تحديثات الأسئلة مش شغالة'), findsNothing);
  });
}

class _NoInstall implements ApkInstaller {
  const _NoInstall();

  @override
  Future<InstallOutcome> install(File apk) async => InstallOutcome.started;
}

void main() {
  setUpAll(() async {
    await loadTestImages();
  });

  late Directory root;
  late Uint8List pack;
  late String sha;

  setUp(() {
    root = Directory.systemTemp.createTempSync('one-row');
    // The real bank with its version moved on, zipped: the store refuses a pack
    // whose bank it cannot parse, which would hide the case under test.
    final Map<String, Object?> realBank =
        jsonDecode(File('assets/bank/bank.json').readAsStringSync()) as Map<String, Object?>;
    realBank['version'] = 'v502';
    final List<int> bankBytes = utf8.encode(jsonEncode(realBank));
    final Archive archive = Archive()
      ..addFile(ArchiveFile('bank.json', bankBytes.length, bankBytes));
    pack = Uint8List.fromList(ZipEncoder().encode(archive)!);
    sha = sha256.convert(pack).toString();
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  ContentUpdater contentWith(ContentFetcher fetcher) => ContentUpdater(
    checker: ContentChecker(
      fetcher: fetcher,
      manifestUrl: Uri.parse('https://example.test/content.json'),
      currentVersion: 'v501',
    ),
    store: ContentPackStore(root: Directory('${root.path}/content'), fetcher: fetcher),
  );

  /// An app updater on the variant A row: it shows nothing while the app is
  /// current, which is the state the content line has to be able to use.
  UpdateController appUpdater(String version) {
    final AppVersion current = AppVersion.parse('0.2.4');
    return UpdateController(
      current: current,
      checker: UpdateChecker(
        fetcher: _Body(
          '{"version":"$version","apks":{"arm64-v8a":{"url":"https://example.test/app.apk",'
          '"sha256":"${'a' * 64}","bytes":1}}}',
        ),
        manifestUrl: Uri.parse('https://example.test/update.json'),
        current: current,
        abi: 'arm64-v8a',
      ),
      downloader: UpdateDownloader(
        directory: () async => root,
        open: (Uri _) => const Stream<List<int>>.empty(),
      ),
      installer: const _NoInstall(),
      rowStyle: UpdateRowStyle.onlyWhenThereIsNews,
      policy: const DownloadPolicy(autoOnWifi: false),
    );
  }

  UpdateController quietApp() {
    final AppVersion current = AppVersion.parse('0.2.4');
    return UpdateController(
      current: current,
      checker: UpdateChecker(
        fetcher: _Body(
          '{"version":"0.2.4","apks":{"arm64-v8a":{"url":"https://example.test/app.apk",'
          '"sha256":"${'a' * 64}","bytes":1}}}',
        ),
        manifestUrl: Uri.parse('https://example.test/update.json'),
        current: current,
        abi: 'arm64-v8a',
      ),
      downloader: UpdateDownloader(
        directory: () async => root,
        open: (Uri _) => const Stream<List<int>>.empty(),
      ),
      installer: const _NoInstall(),
      rowStyle: UpdateRowStyle.onlyWhenThereIsNews,
    );
  }

  test('a published content pack is the app updater\'s own view type', () async {
    final UpdateController app = appUpdater('0.2.4');
    addTearDown(app.dispose);
    await app.checkQuietly();
    expect(app.rowVisible, isFalse, reason: 'a current app shows no row');

    final ContentUpdater content = contentWith(
      _Body(
        '{"version":"v502","archive":{"url":"https://example.test/p.zip","sha256":"$sha",'
        '"bytes":${pack.length}}}',
        pack: pack,
      ),
    );
    addTearDown(content.dispose);
    await content.run();

    expect(content.view, isA<UpdateInstalled>());
    final UpdateRowChoice shown = selectUpdateRow(app: app, content: content)!;
    expect(shown.fromContent, isTrue);
    // The row draws the very object the publish produced. Not a copy of its
    // words, not a translation into a second vocabulary: the same instance.
    expect(identical(shown.view, content.view), isTrue);
    // And that instance is the class the app updater speaks for its own install.
    expect(
      shown.view.runtimeType,
      UpdateInstalled(AppVersion.parse('0.2.5')).runtimeType,
    );
  });

  test('an app update and a content publish are one class, two sentences', () {
    // If these ever split back into two hierarchies this comparison stops
    // compiling, which is the point: one row, one vocabulary.
    final UpdateView fromApp = UpdateInstalled(AppVersion.parse('0.2.5'));
    const UpdateView fromContent = UpdateInstalled(
      null,
      sentence: 'نزلت أسئلة جديدة (v502) · هتظهر لما تفتح اللعبة تاني',
    );
    expect(fromApp.runtimeType, fromContent.runtimeType);
    expect(fromApp.phase, fromContent.phase);
    expect(fromApp.message, contains('النسخة'));
    expect(fromContent.message, contains('أسئلة جديدة'));
  });

  test('the app row wins while an app update is pending', () async {
    final UpdateController app = appUpdater('0.2.5');
    addTearDown(app.dispose);
    await app.checkQuietly();
    expect(app.view, isA<UpdateOffer>());

    final ContentUpdater content = contentWith(_Body('{"version":"v502"'));
    addTearDown(content.dispose);
    await content.run();
    expect(content.view, isA<UpdateFailed>());

    final UpdateRowChoice shown = selectUpdateRow(app: app, content: content)!;
    expect(shown.fromContent, isFalse);
    expect(identical(shown.view, app.view), isTrue);
  });

  test('with nothing to say from either side there is no row', () async {
    final UpdateController app = appUpdater('0.2.4');
    addTearDown(app.dispose);
    await app.checkQuietly();

    final ContentUpdater content = contentWith(
      _Body(
        '{"version":"v501","archive":{"url":"https://example.test/p.zip",'
        '"sha256":"${'a' * 64}","bytes":1}}',
      ),
    );
    addTearDown(content.dispose);
    await content.run();
    expect(content.view, isNull);

    expect(selectUpdateRow(app: app, content: content), isNull);
  });

  _unavailableCase(quietApp);

  testWidgets('one section draws the content failure and its retry runs content', (
    WidgetTester tester,
  ) async {
    final UpdateController app = appUpdater('0.2.4');
    addTearDown(app.dispose);
    await app.checkQuietly();

    final _Body fetcher = _Body('{"version":"v502"');
    final ContentUpdater content = contentWith(fetcher);
    addTearDown(content.dispose);
    await content.run();
    final UpdateView failed = content.view!;
    expect(failed, isA<UpdateFailed>());

    await tester.pumpWidget(
      AppScope(
        state: AppState(registry: buildRegistryForTest(), bank: null, images: testImages),
        child: MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: UpdateSection(controller: app, content: content),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(UpdateSection), findsOneWidget);
    expect(find.text(failed.message), findsOneWidget);
    // The app's own header and buttons do not come with it: this line is the
    // content's, and the only action on it is the content's own retry.
    expect(find.textContaining('آخر فحص'), findsNothing);
    expect(find.text('نزّل التحديث'), findsNothing);
    // The content path's own next step. The app's sentence here promises a
    // resume from the bytes already downloaded, which is true of the APK
    // downloader and false of the content fetch, so it must not appear.
    expect(find.textContaining('هنحاول تاني لوحدنا'), findsOneWidget);
    expect(find.textContaining('هنكمّل من اللي نزل'), findsNothing);

    final int before = fetcher.fetches;
    await tester.tap(find.text('جرّب تاني'));
    await tester.pumpAndSettle();
    expect(fetcher.fetches, before + 1, reason: 'the retry re-runs the content check');
  });
}
