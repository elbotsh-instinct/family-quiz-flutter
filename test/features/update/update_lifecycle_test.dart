import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/apk_identity.dart';
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_store.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// The lifecycle after the diagnosis: one state, a person's hand on the
/// transfer, an identity gate before Android is handed anything, and an install
/// that is only called done when a later launch proves it.
void main() {
  late Directory folder;
  final List<int> payload = List<int>.generate(2048, (int i) => i % 251);

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('update-lifecycle');
  });

  tearDown(() async {
    if (folder.existsSync()) {
      await folder.delete(recursive: true);
    }
  });

  UpdateController controllerFor({
    required Directory directory,
    required Stream<List<int>> Function(Uri) open,
    ApkVerifier? verifier,
    UpdateStore? store,
    UpdateDownloader? downloader,
    ApkInstaller? installer,
    int currentBuild = 24,
    String version = '0.1.2',
  }) {
    final UpdateAsset asset = UpdateAsset(
      url: Uri.parse('https://example.test/app.apk'),
      sha256: sha256.convert(payload).toString(),
      bytes: payload.length,
    );
    return UpdateController(
      current: AppVersion.parse(version),
      currentBuild: currentBuild,
      store: store,
      verifier: verifier,
      checker: UpdateChecker(
        fetcher: _Manifest(
          '{"version":"0.1.3","build":25,"apks":{"arm64-v8a":{"url":"${asset.url}",'
          '"sha256":"${asset.sha256}","bytes":${asset.bytes}}}}',
        ),
        manifestUrl: Uri.parse('https://example.test/update.json'),
        current: AppVersion.parse(version),
        currentBuild: currentBuild,
        abi: 'arm64-v8a',
      ),
      downloader:
          downloader ??
          UpdateDownloader(
            directory: () async => directory,
            open: open,
            // The waits are proven in the downloader's own test; here they only
            // make the case slow.
            sleep: (Duration _) async {},
          ),
      installer: installer ?? _Installer(),
    );
  }

  group('the identity gate', () {
    test('a package that is not this app is refused before the installer sees it', () async {
      final _Installer installer = _Installer();
      final UpdateController subject = controllerFor(
        directory: folder,
        open: (Uri _) => Stream<List<int>>.fromIterable(<List<int>>[payload]),
        installer: installer,
        verifier: const _Identity(
          ApkIdentity(packageName: 'com.example.other', versionCode: 99, signatureSha256: 'a'),
        ),
      );
      addTearDown(subject.dispose);

      await subject.check();
      await subject.download();
      await subject.install();

      expect(installer.handed, isEmpty, reason: 'a foreign package reached the installer');
      expect(subject.view, isA<UpdateInstallFailed>());
      expect(subject.view.message, contains('مش نسخة من ليلة الألعاب'));
      expect(RegExp(r'[A-Za-z]').hasMatch(subject.view.message), isFalse);
      // The file is kept: it is still the proven download, and the next attempt
      // does not pay for it again.
      expect((subject.view as UpdateInstallFailed).file.existsSync(), isTrue);
    });

    test('a lower versionCode is refused as a downgrade', () async {
      final _Installer installer = _Installer();
      final UpdateController subject = controllerFor(
        directory: folder,
        open: (Uri _) => Stream<List<int>>.fromIterable(<List<int>>[payload]),
        installer: installer,
        verifier: const _Identity(
          ApkIdentity(
            packageName: 'com.elbotsh.family_quiz',
            versionCode: 23,
            signatureSha256: 'a',
            ownSignatureSha256: 'a',
          ),
        ),
      );
      addTearDown(subject.dispose);

      await subject.check();
      await subject.download();
      await subject.install();

      expect(installer.handed, isEmpty);
      expect(subject.view.message, contains('أقدم'));
    });

    test('a matching build with the same certificate is handed over', () async {
      final _Installer installer = _Installer();
      final UpdateController subject = controllerFor(
        directory: folder,
        open: (Uri _) => Stream<List<int>>.fromIterable(<List<int>>[payload]),
        installer: installer,
        verifier: const _Identity(
          ApkIdentity(
            packageName: 'com.elbotsh.family_quiz',
            versionCode: 25,
            signatureSha256: 'abc',
            ownSignatureSha256: 'abc',
          ),
        ),
      );
      addTearDown(subject.dispose);

      await subject.check();
      await subject.download();
      await subject.install();

      expect(installer.handed, hasLength(1));
      expect(subject.phase.name, 'installerOpened');
    });
  });

  group('the person holds the transfer', () {
    test('pausing keeps the bytes, and resuming finishes the same file', () async {
      final StreamController<List<int>> feed = StreamController<List<int>>();
      final UpdateController subject = controllerFor(
        directory: folder,
        open: (Uri _) => feed.stream,
      );
      addTearDown(subject.dispose);

      await subject.check();
      final Future<void> running = subject.download();
      feed.add(payload.sublist(0, 512));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      subject.pause();
      feed.add(payload.sublist(512, 1024));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(subject.view, isA<UpdatePaused>(), reason: 'pausing did not show as paused');

      await subject.resume();
      feed.add(payload.sublist(1024));
      await feed.close();
      await running;

      expect(subject.view, isA<UpdateReady>());
      expect(sha256.convert((subject.view as UpdateReady).file.readAsBytesSync()).toString(),
          sha256.convert(payload).toString());
    });

    test('cancelling stops the transfer and keeps what arrived', () async {
      final StreamController<List<int>> feed = StreamController<List<int>>();
      final UpdateController subject = controllerFor(
        directory: folder,
        open: (Uri _) => feed.stream,
      );
      addTearDown(subject.dispose);

      await subject.check();
      final Future<void> running = subject.download();
      feed.add(payload.sublist(0, 700));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      subject.cancel();
      await running;

      expect(subject.view, isA<UpdateCancelled>());
      final List<File> kept = folder.listSync().whereType<File>().toList();
      expect(kept, hasLength(1), reason: 'the partial is the work already done');
      expect(kept.single.lengthSync(), 700);
      await feed.close();
    });
  });

  group('an install is proven, never assumed', () {
    test('a launch on the new build says the update worked, once', () async {
      final UpdateStore store = UpdateStore(file: File('${folder.path}/state.json'));
      await store.write(
        UpdateRecord(
          pending: PendingInstall(
            version: AppVersion.parse('0.1.3'),
            build: 25,
            sha256: 'a' * 64,
            requestedAt: DateTime.utc(2026, 12, 17),
          ),
        ),
      );
      final UpdateController subject = controllerFor(
        directory: folder,
        open: (Uri _) => const Stream<List<int>>.empty(),
        store: store,
        version: '0.1.3',
        currentBuild: 25,
      );
      addTearDown(subject.dispose);

      await subject.confirmPendingInstall();

      expect(subject.view, isA<UpdateInstalled>());
      expect(subject.view.message, contains('0.1.3'));
      expect((await store.read()).pending, isNull, reason: 'the proof is recorded once');

      // And the next launch has nothing left to claim.
      final UpdateController again = controllerFor(
        directory: folder,
        open: (Uri _) => const Stream<List<int>>.empty(),
        store: store,
        version: '0.1.3',
        currentBuild: 25,
      );
      addTearDown(again.dispose);
      await again.confirmPendingInstall();
      expect(again.view, isA<UpdateIdle>());
    });

    test('a launch on the old build proves nothing', () async {
      final UpdateStore store = UpdateStore(file: File('${folder.path}/state.json'));
      await store.write(
        UpdateRecord(
          pending: PendingInstall(
            version: AppVersion.parse('0.1.3'),
            build: 25,
            sha256: 'a' * 64,
            requestedAt: DateTime.utc(2026, 12, 17),
          ),
        ),
      );
      final UpdateController subject = controllerFor(
        directory: folder,
        open: (Uri _) => const Stream<List<int>>.empty(),
        store: store,
        version: '0.1.2',
        currentBuild: 24,
      );
      addTearDown(subject.dispose);

      // The record carries a fixed requestedAt, so the clock is fixed with it.
      // On the wall clock this aged into the staleness rule: eight days after it
      // was written the record was dropped as too old, which is the correct
      // decision and looked exactly like this test failing.
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 17, 2)), subject.confirmPendingInstall);

      expect(subject.view, isA<UpdateIdle>());
      expect((await store.read()).pending, isNotNull, reason: 'the record waits for the proof');
    });

    test('coming back from settings re-reads the permission', () async {
      final UpdateController subject = controllerFor(
        directory: folder,
        open: (Uri _) => Stream<List<int>>.fromIterable(<List<int>>[payload]),
        installer: _Installer(InstallOutcome.needsPermission),
        verifier: const _Identity(
          ApkIdentity(
            packageName: 'com.elbotsh.family_quiz',
            versionCode: 25,
            signatureSha256: 'abc',
            ownSignatureSha256: 'abc',
          ),
          allow: true,
        ),
      );
      addTearDown(subject.dispose);

      await subject.check();
      await subject.download();
      await subject.install();
      expect(subject.phase.name, 'awaitingPermission');

      await subject.onResumed();

      expect(subject.phase.name, 'readyToInstall', reason: 'the row kept asking for a granted permission');
      expect(subject.view.message, contains('جاهز للتركيب'));
    });
  });

  test('a check records when it happened, so the row can say "last check"', () async {
    final UpdateController subject = controllerFor(
      directory: folder,
      open: (Uri _) => const Stream<List<int>>.empty(),
    );
    addTearDown(subject.dispose);

    expect(subject.lastCheckAt, isNull);
    await subject.check();
    expect(subject.lastCheckAt, isNotNull);
  });
}

class _Manifest implements ContentFetcher {
  _Manifest(this.body);

  final String body;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => Uint8List.fromList(body.codeUnits);
}

class _Installer implements ApkInstaller {
  _Installer([this.outcome = InstallOutcome.started]);

  final InstallOutcome outcome;
  final List<File> handed = <File>[];

  @override
  Future<InstallOutcome> install(File apk) async {
    handed.add(apk);
    return outcome;
  }
}

class _Identity implements ApkVerifier {
  const _Identity(this.identity, {this.allow = false});

  final ApkIdentity identity;
  final bool allow;

  @override
  Future<ApkIdentity?> inspect(File apk) async => identity;

  @override
  Future<bool> canInstall() async => allow;
}
