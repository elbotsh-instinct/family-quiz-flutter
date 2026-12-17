import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/content/content_pack_store.dart'
    show ContentFetcher, ContentPackException;
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:family_quiz/features/update/update_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';

class _ManifestFetcher implements ContentFetcher {
  _ManifestFetcher(this.body, {this.failure});

  final String body;
  final Exception? failure;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    final Exception? fail = failure;
    if (fail != null) {
      throw fail;
    }
    return Uint8List.fromList(body.codeUnits);
  }
}

final List<int> payload = List<int>.generate(32, (int i) => i);

UpdateAsset assetFor(List<int> bytes) => UpdateAsset(
  url: Uri.parse('https://example.test/app.apk'),
  sha256: sha256.convert(bytes).toString(),
  bytes: bytes.length,
);

/// Stands in for the phone: records what it was handed and answers as told.
class _Installer implements ApkInstaller {
  _Installer(this.outcome, {this.failure});

  final InstallOutcome outcome;
  final Exception? failure;
  final List<File> handed = <File>[];

  @override
  Future<InstallOutcome> install(File apk) async {
    handed.add(apk);
    final Exception? fail = failure;
    if (fail != null) {
      throw fail;
    }
    return outcome;
  }
}

UpdateController controller({
  required AppVersion current,
  String? manifest,
  Exception? manifestFailure,
  List<int>? download,
  Exception? downloadFailure,
  Directory? directory,
  ApkInstaller? installer,
}) {
  final UpdateAsset asset = assetFor(download ?? payload);
  final String body =
      manifest ??
      '{"version":"0.1.3","apks":{"arm64-v8a":{"url":"https://example.test/app.apk",'
          '"sha256":"${asset.sha256}","bytes":${asset.bytes}}}}';
  return UpdateController(
    current: current,
    checker: UpdateChecker(
      fetcher: _ManifestFetcher(body, failure: manifestFailure),
      manifestUrl: Uri.parse('https://example.test/update.json'),
      current: current,
      abi: 'arm64-v8a',
    ),
    downloader: UpdateDownloader(
      directory: () async => directory ?? Directory.systemTemp.createTempSync('update-section'),
      open: (Uri _) => downloadFailure != null
          ? Stream<List<int>>.error(downloadFailure)
          : Stream<List<int>>.fromIterable(<List<int>>[download ?? payload]),
    ),
    installer: installer ?? _Installer(InstallOutcome.started),
  );
}

Future<void> pumpSection(WidgetTester tester, UpdateController subject) async {
  await tester.pumpWidget(
    AppScope(
      state: AppState(registry: buildRegistryForTest(), bank: null, images: testImages),
      child: MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: UpdateSection(controller: subject),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await loadTestImages();
  });

  testWidgets('the row starts by naming the version it is on', (WidgetTester tester) async {
    final UpdateController subject = controller(current: AppVersion.parse('0.1.2'));
    addTearDown(subject.dispose);
    await pumpSection(tester, subject);

    expect(find.textContaining('0.1.2'), findsOneWidget);
    expect(find.text('تحقق من التحديثات'), findsOneWidget);
  });

  testWidgets('up to date names the version, not just the mood', (WidgetTester tester) async {
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.3'),
      manifest:
          '{"version":"0.1.3","apks":{"arm64-v8a":{"url":"https://example.test/a.apk",'
          '"sha256":"${'a' * 64}","bytes":1}}}',
    );
    addTearDown(subject.dispose);
    await pumpSection(tester, subject);

    await tester.tap(find.text('تحقق من التحديثات'));
    await tester.pumpAndSettle();

    expect(find.textContaining('أنت على آخر نسخة (0.1.3)'), findsOneWidget);
  });

  testWidgets('a newer version offers the download, then hands the file to the installer', (
    WidgetTester tester,
  ) async {
    final Directory temp = Directory.systemTemp.createTempSync('update-section-ready');
    addTearDown(() => temp.deleteSync(recursive: true));
    final _Installer installer = _Installer(InstallOutcome.started);
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.2'),
      directory: temp,
      installer: installer,
    );
    addTearDown(subject.dispose);
    await pumpSection(tester, subject);

    await tester.tap(find.text('تحقق من التحديثات'));
    await tester.pumpAndSettle();
    expect(find.textContaining('في نسخة جديدة 0.1.3'), findsOneWidget);

    // The download writes a file, and real file I/O never completes inside the
    // fake-async zone a widget test builds. runAsync gives it a real zone; the
    // pump after it renders the state the download left behind.
    await tester.runAsync(subject.download);
    await tester.pumpAndSettle();

    expect(find.textContaining('جاهز للتركيب'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.tap(find.text('ثبّت التحديث'));
    await tester.pumpAndSettle();

    // What the phone is told, and what the row may claim afterwards: the
    // installer screen opened, not that anything was installed.
    expect(installer.handed, hasLength(1));
    expect(installer.handed.single.existsSync(), isTrue);
    expect(installer.handed.single.lengthSync(), greaterThan(0));
    expect(find.textContaining('شاشة التركيب اتفتحت'), findsOneWidget);
    expect(find.textContaining('اتثبتت'), findsNothing);
  });

  testWidgets('a phone that has not allowed installs is told what to do about it', (
    WidgetTester tester,
  ) async {
    final Directory temp = Directory.systemTemp.createTempSync('update-section-permission');
    addTearDown(() => temp.deleteSync(recursive: true));
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.2'),
      directory: temp,
      installer: _Installer(InstallOutcome.needsPermission),
    );
    addTearDown(subject.dispose);
    await pumpSection(tester, subject);

    await tester.runAsync(subject.check);
    await tester.runAsync(subject.download);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ثبّت التحديث'));
    await tester.pumpAndSettle();

    expect(find.textContaining('تسمح لليلة الألعاب'), findsOneWidget);
    // The way forward stays on screen, and the button says where it goes: it
    // opens Android's settings, so it may not be labelled "try installing
    // again". Once the permission is granted, the same button becomes install.
    expect(find.text('افتح الإعدادات'), findsOneWidget);
  });

  testWidgets('an installer that refuses says why and keeps the file', (WidgetTester tester) async {
    final Directory temp = Directory.systemTemp.createTempSync('update-section-refused');
    addTearDown(() => temp.deleteSync(recursive: true));
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.2'),
      directory: temp,
      installer: _Installer(
        InstallOutcome.started,
        failure: const InstallRefused('missing_apk', 'no file at /nope.apk'),
      ),
    );
    addTearDown(subject.dispose);
    await pumpSection(tester, subject);

    await tester.runAsync(subject.check);
    await tester.runAsync(subject.download);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ثبّت التحديث'));
    await tester.pumpAndSettle();

    expect(find.textContaining('التركيب مش راضي يبدأ'), findsOneWidget);
    // The technical cause stays in the log. A player sees Arabic, not the
    // installer's error code in English.
    expect(find.textContaining('missing_apk'), findsNothing);
    expect(find.text('جرّب تاني'), findsOneWidget);
  });

  testWidgets('a failed check says so instead of pretending to be current', (
    WidgetTester tester,
  ) async {
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.2'),
      manifestFailure: const ContentPackException('الشبكة قطعت'),
    );
    addTearDown(subject.dispose);
    await pumpSection(tester, subject);

    await tester.tap(find.text('تحقق من التحديثات'));
    await tester.pumpAndSettle();

    expect(find.textContaining('مش قادرين نتأكد'), findsOneWidget);
    expect(find.textContaining('آخر نسخة'), findsNothing);
  });

  group('the launch check speaks only when there is something to do', () {
    test('a newer version is offered without anyone pressing check', () async {
      final UpdateController subject = controller(current: AppVersion.parse('0.1.2'));
      addTearDown(subject.dispose);

      await subject.checkQuietly();

      expect(subject.view, isA<UpdateOffer>());
      expect(subject.canDownload, isTrue);
    });

    test('being on the newest version is stated only after a check', () async {
      final UpdateController subject = controller(
        current: AppVersion.parse('0.1.3'),
        manifest:
            '{"version":"0.1.3","apks":{"arm64-v8a":{"url":"https://example.test/a.apk",'
            '"sha256":"${'a' * 64}","bytes":1}}}',
      );
      addTearDown(subject.dispose);

      // Before the check the row names the version without judging it.
      expect(subject.view, isA<UpdateIdle>());
      expect(subject.view.message, contains('0.1.3'));

      await subject.checkQuietly();

      // After it, "you are on the latest" is something that was checked.
      expect(subject.view, isA<UpdateCurrent>());
      expect(subject.view.message, contains('0.1.3'));
    });

    test('a network that is not there says nothing at launch', () async {
      final UpdateController subject = controller(
        current: AppVersion.parse('0.1.2'),
        manifestFailure: const ContentPackException('الشبكة قطعت'),
      );
      addTearDown(subject.dispose);

      await subject.checkQuietly();

      expect(subject.view, isA<UpdateIdle>());
      expect(subject.view.message, isNot(contains('مش قادرين')));
    });

    test('a quiet check never replaces an update that is already offered', () async {
      final UpdateController subject = controller(current: AppVersion.parse('0.1.2'));
      addTearDown(subject.dispose);
      await subject.check();
      final UpdateView before = subject.view;

      await subject.checkQuietly();

      expect(subject.view, isA<UpdateOffer>());
      expect(subject.view.message, before.message);
    });
  });
}
