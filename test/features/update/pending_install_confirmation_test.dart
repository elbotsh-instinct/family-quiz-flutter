import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/download_control.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_store.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// What proves an install, and what only looks like it.
///
/// The six cases here are the ones an independent review named. The defect they
/// exist for: the confirmation compared the version *name*, so a phone running
/// 0.2.1 build 24 would "confirm" a record written for 0.2.1 build 25 - same
/// name, older code, and the row would claim an update that never happened.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  final List<int> payload = List<int>.generate(8 * 1024, (int i) => (i * 7) % 253);
  late String sha;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('pending-install');
    sha = sha256.convert(payload).toString();
  });

  tearDown(() {
    // A controller may still be finishing a write when the test ends. The
    // directory is scratch; a write that lands after it is gone is noise, not a
    // failure, so the delete tolerates it instead of turning it into one.
    if (folder.existsSync()) {
      try {
        folder.deleteSync(recursive: true);
      } on FileSystemException {
        // A write was still in flight.
      }
    }
  });

  UpdateStore storeAt() => UpdateStore(file: File('${folder.path}/state.json'));

  PendingInstall pending(String version, int build, {DateTime? at}) => PendingInstall(
    version: AppVersion.parse(version),
    build: build,
    sha256: sha,
    requestedAt: at ?? DateTime.utc(2026, 12, 17, 1),
    notes: '{"welcome":"أهلاً","highlights":["حاجة جديدة"]}',
  );

  UpdateController controllerFor({
    required UpdateStore store,
    String current = '0.2.0',
    int currentBuild = 24,
    ApkInstaller? installer,
  }) => UpdateController(
    current: AppVersion.parse(current),
    currentBuild: currentBuild,
    store: store,
    checker: UpdateChecker(
      fetcher: _Manifest(
        '{"version":"0.2.1","build":25,"apks":{"arm64-v8a":{"url":"https://example.test/a.apk",'
        '"sha256":"$sha","bytes":${payload.length}}}}',
      ),
      manifestUrl: Uri.parse('https://example.test/update.json'),
      current: AppVersion.parse(current),
      currentBuild: currentBuild,
      abi: 'arm64-v8a',
    ),
    downloader: _Instant(payload, folder),
    installer: installer ?? const _Quiet(),
  );

  group('an install is proven by the build, not by the name', () {
    test('the same version name on an older build is not a successful update', () async {
      final UpdateStore store = storeAt();
      await store.write(UpdateRecord(pending: pending('0.2.1', 25)));
      // The phone says 0.2.1 build 24: the name matches the record and the code
      // is older. Before the fix this claimed the update had worked.
      final UpdateController subject = controllerFor(store: store, current: '0.2.1', currentBuild: 24);
      addTearDown(subject.dispose);

      await subject.confirmPendingInstall();

      expect(subject.view, isNot(isA<UpdateInstalled>()));
      expect(subject.whatsNew, isNull, reason: 'nothing was installed, so nothing is new');
      expect((await store.read()).pending, isNotNull, reason: 'the attempt is still unproven');
    });

    test('a launch on the exact build confirms it, once, and shows what is new', () async {
      final UpdateStore store = storeAt();
      await store.write(UpdateRecord(pending: pending('0.2.1', 25)));
      final UpdateController subject = controllerFor(store: store, current: '0.2.1', currentBuild: 25);
      addTearDown(subject.dispose);

      await subject.confirmPendingInstall();

      expect(subject.view, isA<UpdateInstalled>());
      expect(subject.whatsNew, isNotNull);
      expect((await store.read()).pending, isNull);

      // The second launch says nothing: it was proven once.
      final UpdateController again = controllerFor(store: store, current: '0.2.1', currentBuild: 25);
      addTearDown(again.dispose);
      await again.confirmPendingInstall();
      expect(again.view, isNot(isA<UpdateInstalled>()));
    });

    test('installing something newer than the record clears it and claims nothing', () async {
      final UpdateStore store = storeAt();
      await store.write(UpdateRecord(pending: pending('0.2.1', 25)));
      final UpdateController subject = controllerFor(store: store, current: '0.2.2', currentBuild: 26);
      addTearDown(subject.dispose);

      await subject.confirmPendingInstall();

      expect(subject.view, isNot(isA<UpdateInstalled>()));
      expect(subject.whatsNew, isNull);
      expect((await store.read()).pending, isNull, reason: 'a record that can never come true');
    });

    test('a record older than a week is dropped rather than believed', () async {
      final UpdateStore store = storeAt();
      await store.write(UpdateRecord(pending: pending('0.2.1', 25, at: DateTime.utc(2026, 12, 1))));
      final UpdateController subject = controllerFor(store: store, current: '0.2.1', currentBuild: 25);
      addTearDown(subject.dispose);

      await withClock(Clock.fixed(DateTime.utc(2026, 12, 17)), subject.confirmPendingInstall);

      expect(subject.view, isNot(isA<UpdateInstalled>()));
      expect(subject.whatsNew, isNull);
      expect((await store.read()).pending, isNull);
    });

    test('reopening with no install having happened keeps the attempt unproven', () async {
      final UpdateStore store = storeAt();
      await store.write(UpdateRecord(pending: pending('0.2.1', 25)));
      final UpdateController subject = controllerFor(store: store);
      addTearDown(subject.dispose);

      await subject.confirmPendingInstall();

      expect(subject.view, isNot(isA<UpdateInstalled>()));
      expect((await store.read()).pending, isNotNull);
    });

    test('a record from before build numbers is judged by its name', () async {
      final UpdateStore store = storeAt();
      await store.write(UpdateRecord(pending: pending('0.2.1', 0)));
      final UpdateController subject = controllerFor(store: store, current: '0.2.1', currentBuild: 24);
      addTearDown(subject.dispose);

      await subject.confirmPendingInstall();

      expect(subject.view, isA<UpdateInstalled>(), reason: 'old records have only a name to go on');
    });
  });

  group('the attempt is recorded before the installer opens', () {
    test('cancelling the install leaves a record and no claim', () async {
      final UpdateStore store = storeAt();
      late bool recordedBeforeOpen;
      final UpdateController subject = controllerFor(
        store: store,
        installer: _Recorder((_) async {
          // The installer is about to take the screen. If the app dies here,
          // this record is the only thing the next launch can check.
          recordedBeforeOpen = (await store.read()).pending != null;
          return InstallOutcome.started;
        }),
      );
      addTearDown(subject.dispose);

      await subject.check();
      await subject.download();
      expect(subject.view, isA<UpdateReady>());
      await subject.install();

      expect(recordedBeforeOpen, isTrue, reason: 'written before the installer, not after it');
      expect((await store.read()).pending, isNotNull);

      // The person backed out of the system installer: the app comes back on the
      // old build, and nothing may be claimed.
      final UpdateController relaunch = controllerFor(store: store, current: '0.2.0', currentBuild: 24);
      addTearDown(relaunch.dispose);
      await relaunch.confirmPendingInstall();
      expect(relaunch.view, isNot(isA<UpdateInstalled>()));
      expect(relaunch.whatsNew, isNull);
    });

    test('needing the permission records nothing, because nothing was handed over', () async {
      final UpdateStore store = storeAt();
      final UpdateController subject = controllerFor(
        store: store,
        installer: const _Quiet(InstallOutcome.needsPermission),
      );
      addTearDown(subject.dispose);

      await subject.check();
      await subject.download();
      await subject.install();

      expect(subject.view, isA<UpdateReady>());
      expect((subject.view as UpdateReady).step, InstallStep.needsPermission);
      expect((await store.read()).pending, isNull, reason: 'the settings screen opened, not the installer');
    });

    test('an installer that refuses records nothing', () async {
      final UpdateStore store = storeAt();
      final UpdateController subject = controllerFor(
        store: store,
        installer: _Refusing(),
      );
      addTearDown(subject.dispose);

      await subject.check();
      await subject.download();
      await subject.install();

      expect(subject.view, isA<UpdateInstallFailed>());
      expect((await store.read()).pending, isNull);
    });
  });
}

class _Manifest implements ContentFetcher {
  const _Manifest(this.body);

  final String body;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => Uint8List.fromList(body.codeUnits);
}

/// A downloader that finishes at once with the bytes already on disk.
class _Instant extends UpdateDownloader {
  _Instant(this.payload, this.folder)
    : super(
        directory: () async => folder,
        open: (Uri _) => const Stream<List<int>>.empty(),
      );

  final List<int> payload;
  final Directory folder;

  @override
  Stream<UpdateDownload> download(
    UpdateAsset asset, {
    required AppVersion version,
    DownloadControl? control,
    Future<int?> Function(Directory folder)? freeBytes,
  }) async* {
    final File file = File('${folder.path}/family-quiz-${asset.sha256.substring(0, 12)}.apk');
    file.writeAsBytesSync(payload);
    yield UpdateDownloadProgress(received: payload.length, total: payload.length);
    yield UpdateReadyToInstall(file: file, version: version);
  }
}

class _Quiet implements ApkInstaller {
  const _Quiet([this.outcome = InstallOutcome.started]);

  final InstallOutcome outcome;

  @override
  Future<InstallOutcome> install(File apk) async => outcome;
}

class _Recorder implements ApkInstaller {
  _Recorder(this.onInstall);

  final Future<InstallOutcome> Function(File apk) onInstall;

  @override
  Future<InstallOutcome> install(File apk) => onInstall(apk);
}

class _Refusing implements ApkInstaller {
  @override
  Future<InstallOutcome> install(File apk) async =>
      throw const InstallRefused('install_failed', 'the installer did not open');
}
