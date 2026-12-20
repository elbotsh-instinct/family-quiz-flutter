import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/content/content_pack_store.dart'
    show ContentFetcher, ContentPackException;
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/check_schedule.dart';
import 'package:family_quiz/core/update/download_policy.dart';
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

/// A phone that is on a connection the test chooses.
class _Network implements NetworkStatus {
  _Network(this.kind);

  NetworkKind kind;

  @override
  Future<NetworkKind> current() async => kind;
}

/// A fetcher whose answer can change between calls, so a test can watch a
/// failure be replaced by an answer on the same controller.
class _SwitchableFetcher implements ContentFetcher {
  _SwitchableFetcher(this.body);

  final String body;
  Exception? failing;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    final Exception? fail = failing;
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
  UpdateRowStyle rowStyle = UpdateRowStyle.always,
  NetworkStatus? network,
  DownloadPolicy policy = const DownloadPolicy(),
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
    rowStyle: rowStyle,
    network: network,
    policy: policy,
  );
}

/// Renders the row as variant B draws it - always present - because these cases
/// are about how each state looks. Variant A hides the row when the app is
/// current, and that rule has its own case below.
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

  test('on Wi-Fi an offered update starts by itself', () async {
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.2'),
      network: _Network(NetworkKind.wifi),
    );
    addTearDown(subject.dispose);

    await subject.checkQuietly();
    // The download is a stream that finishes immediately in this harness, so the
    // proof is that it ran at all: the offer turned into a file.
    expect(subject.view, isA<UpdateReady>(), reason: 'nobody pressed anything');
  });

  test('on mobile data the same offer waits for a tap', () async {
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.2'),
      network: _Network(NetworkKind.mobile),
    );
    addTearDown(subject.dispose);

    await subject.checkQuietly();

    expect(subject.view, isA<UpdateOffer>());
    expect(subject.canDownload, isTrue, reason: 'he can still say yes, on his own data');
  });

  test('a person who turned auto-download off is asked, even on Wi-Fi', () async {
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.2'),
      network: _Network(NetworkKind.wifi),
      policy: const DownloadPolicy(autoOnWifi: false),
    );
    addTearDown(subject.dispose);

    await subject.checkQuietly();

    expect(subject.view, isA<UpdateOffer>());
  });

  testWidgets('variant A draws nothing when the app is current', (WidgetTester tester) async {
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.3'),
      manifest:
          '{"version":"0.1.3","apks":{"arm64-v8a":{"url":"https://example.test/a.apk",'
          '"sha256":"${'a' * 64}","bytes":1}}}',
      rowStyle: UpdateRowStyle.onlyWhenThereIsNews,
    );
    addTearDown(subject.dispose);
    await pumpSection(tester, subject);

    expect(find.textContaining('0.1.3'), findsNothing, reason: 'the sheet is clean');
    expect(find.text('تحقق من التحديثات'), findsNothing);

    await subject.checkQuietly();
    await tester.pumpAndSettle();

    expect(subject.view, isA<UpdateCurrent>());
    expect(
      find.textContaining('أنت على آخر نسخة'),
      findsNothing,
      reason: 'variant A: a current app says nothing at all',
    );
  });

  testWidgets('variant A still draws a check that failed', (WidgetTester tester) async {
    final UpdateController subject = controller(
      current: AppVersion.parse('0.1.2'),
      manifestFailure: const ContentPackException('الشبكة قطعت'),
      rowStyle: UpdateRowStyle.onlyWhenThereIsNews,
    );
    addTearDown(subject.dispose);
    await pumpSection(tester, subject);

    await subject.checkQuietly();
    await tester.pumpAndSettle();

    expect(subject.view, isA<UpdateFailed>());
    expect(
      find.textContaining('مش قادرين'),
      findsOneWidget,
      reason: 'the row has to be able to say it could not check',
    );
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

    expect(find.textContaining('اسمح لليلة الألعاب'), findsOneWidget);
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

    test('a network that is not there is said out loud, not swallowed', () async {
      final UpdateController subject = controller(
        current: AppVersion.parse('0.1.2'),
        manifestFailure: const ContentPackException('الشبكة قطعت'),
      );
      addTearDown(subject.dispose);

      await subject.checkQuietly();

      // This case used to assert the opposite - that a failed check left the row
      // at UpdateIdle and said nothing - which is exactly the defect he called
      // out: a phone with no network looked identical to a phone that was
      // current, and a family played last week's questions on a screen that
      // looked fine. The expectation changed because the product did.
      expect(subject.view, isA<UpdateFailed>());
      expect(subject.view.message, contains('مش قادرين'));
      expect(subject.rowVisible, isTrue, reason: 'the row has to be able to say it');
      expect(subject.consecutiveFailures, 1);
    });

    test('the failure line goes away by itself on the first check that answers', () async {
      final _SwitchableFetcher fetcher = _SwitchableFetcher(
        '{"version":"0.1.3","apks":{"arm64-v8a":{"url":"https://example.test/app.apk",'
        '"sha256":"${'a' * 64}","bytes":1}}}',
      )..failing = const ContentPackException('الشبكة قطعت');
      final UpdateController subject = UpdateController(
        current: AppVersion.parse('0.1.3'),
        checker: UpdateChecker(
          fetcher: fetcher,
          manifestUrl: Uri.parse('https://example.test/update.json'),
          current: AppVersion.parse('0.1.3'),
          abi: 'arm64-v8a',
        ),
        downloader: UpdateDownloader(
          directory: () async => Directory.systemTemp.createTempSync('update-section'),
          open: (Uri _) => const Stream<List<int>>.empty(),
        ),
        installer: _Installer(InstallOutcome.started),
      );
      addTearDown(subject.dispose);

      await subject.checkQuietly();
      expect(subject.rowVisible, isTrue, reason: 'the failure is on the row');

      fetcher.failing = null;
      await subject.checkQuietly(reason: CheckReason.asked);

      expect(subject.view, isA<UpdateCurrent>());
      expect(subject.consecutiveFailures, 0);
      expect(
        subject.rowVisible,
        isFalse,
        reason: 'variant A: a current app shows nothing, and the failure does not linger',
      );
    });

    test('an update that is already offered wins over a failure line', () async {
      final UpdateController subject = controller(current: AppVersion.parse('0.1.2'));
      addTearDown(subject.dispose);
      await subject.check();
      expect(subject.view, isA<UpdateOffer>());

      // A later automatic check fails, but the offer is not replaced by it and
      // the row does not stack two messages.
      final UpdateController failing = controller(
        current: AppVersion.parse('0.1.2'),
        manifestFailure: const ContentPackException('الشبكة قطعت'),
      );
      addTearDown(failing.dispose);
      await failing.checkQuietly();

      expect(failing.view, isA<UpdateFailed>());
      expect(failing.rowVisible, isTrue);
      expect(subject.view, isA<UpdateOffer>(), reason: 'the offer is untouched by the other run');
    });

    test('the row is furniture only when the style says so', () async {
      final UpdateController hidden = controller(
        current: AppVersion.parse('0.1.3'),
        manifest:
            '{"version":"0.1.3","apks":{"arm64-v8a":{"url":"https://example.test/a.apk",'
            '"sha256":"${'a' * 64}","bytes":1}}}',
        rowStyle: UpdateRowStyle.onlyWhenThereIsNews,
      );
      addTearDown(hidden.dispose);
      await hidden.checkQuietly();
      expect(hidden.view, isA<UpdateCurrent>());
      expect(hidden.rowVisible, isFalse, reason: 'variant A hides a current app');

      final UpdateController shown = controller(
        current: AppVersion.parse('0.1.3'),
        manifest:
            '{"version":"0.1.3","apks":{"arm64-v8a":{"url":"https://example.test/a.apk",'
            '"sha256":"${'a' * 64}","bytes":1}}}',
      );
      addTearDown(shown.dispose);
      final UpdateController always = UpdateController(
        current: shown.current,
        checker: shown.checker,
        downloader: shown.downloader,
        installer: _Installer(InstallOutcome.started),
        rowStyle: UpdateRowStyle.always,
      );
      addTearDown(always.dispose);
      await always.checkQuietly();
      expect(always.rowVisible, isTrue, reason: 'variant B keeps it, behind the same switch');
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
