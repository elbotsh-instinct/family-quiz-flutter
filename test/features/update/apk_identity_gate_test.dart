import 'dart:io';
import 'dart:typed_data';

import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/apk_identity.dart';
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/download_control.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_store.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// The gate between a downloaded file and Android's installer.
///
/// The hash proves the bytes are the ones the release described. These cases are
/// about everything the hash cannot prove: whose build it is, whether it is the
/// build that was announced, whether it may install over this phone at all, and
/// what happens when the platform cannot answer those questions.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  final List<int> payload = List<int>.generate(4 * 1024, (int i) => (i * 5) % 251);

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('identity-gate');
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

  /// The controller is put into the ready state, then asked to install. The
  /// verifier answers whatever the case needs, and the installer records whether
  /// it was ever reached.
  Future<(UpdateController, List<File>)> readyWith(ApkIdentity? identity) async {
    final List<File> handed = <File>[];
    final UpdateController subject = UpdateController(
      current: AppVersion.parse('0.2.0'),
      currentBuild: 24,
      store: UpdateStore(file: File('${folder.path}/state.json')),
      verifier: _Verifier(identity),
      checker: UpdateChecker(
        fetcher: const _Manifest(),
        manifestUrl: Uri.parse('https://example.test/update.json'),
        current: AppVersion.parse('0.2.0'),
        currentBuild: 24,
        abi: 'arm64-v8a',
      ),
      downloader: _Instant(payload, folder),
      installer: _Recording(handed),
    );
    await subject.check();
    await subject.download();
    expect(subject.view, isA<UpdateReady>());
    return (subject, handed);
  }

  ApkIdentity identity({
    int versionCode = 25,
    String signature = 'aaaa',
    String? own = 'aaaa',
    List<String> history = const <String>[],
    int signers = 1,
  }) => ApkIdentity(
    packageName: 'com.elbotsh.family_quiz',
    versionCode: versionCode,
    signatureSha256: signature,
    ownSignatureSha256: own,
    ownSignatureHistory: history,
    signerCount: signers,
  );

  test('a matching build signed by the same key is handed to the installer', () async {
    final (UpdateController subject, List<File> handed) = await readyWith(identity());
    addTearDown(subject.dispose);

    await subject.install();

    expect(handed, hasLength(1));
    expect(subject.view, isA<UpdateReady>());
  });

  test('a file whose build is not the announced one is refused', () async {
    // The manifest promised build 25; the file says 26. Not the release anyone
    // reviewed, and the hash cannot tell the difference.
    final (UpdateController subject, List<File> handed) = await readyWith(identity(versionCode: 26));
    addTearDown(subject.dispose);

    await subject.install();

    expect(handed, isEmpty);
    expect(subject.view, isA<UpdateInstallFailed>());
  });

  test('a file no newer than the running build is refused', () async {
    final (UpdateController subject, List<File> handed) =
        await readyWith(identity(versionCode: 24));
    addTearDown(subject.dispose);

    await subject.install();

    expect(handed, isEmpty);
  });

  test('an unreadable installed signature is a refusal, not a pass', () async {
    // The old rule was `own == null ? true : ...`, which turned "could not
    // verify" into "verified". That is the defect this case exists for.
    final (UpdateController subject, List<File> handed) = await readyWith(identity(own: null));
    addTearDown(subject.dispose);

    await subject.install();

    expect(handed, isEmpty, reason: 'a check that could not run may not succeed');
    expect(subject.view, isA<UpdateInstallFailed>());
  });

  test('a key inside the installed app rotation history installs', () async {
    final (UpdateController subject, List<File> handed) = await readyWith(
      identity(signature: 'bbbb', own: 'aaaa', history: <String>['aaaa', 'bbbb']),
    );
    addTearDown(subject.dispose);

    await subject.install();

    expect(handed, hasLength(1), reason: 'Android accepts a key in the lineage');
  });

  test('a key outside the history is refused', () async {
    final (UpdateController subject, List<File> handed) = await readyWith(
      identity(signature: 'cccc', own: 'aaaa', history: <String>['aaaa', 'bbbb']),
    );
    addTearDown(subject.dispose);

    await subject.install();

    expect(handed, isEmpty);
    expect(subject.view, isA<UpdateInstallFailed>());
  });

  test('an APK with more than one signer is refused', () async {
    final (UpdateController subject, List<File> handed) = await readyWith(identity(signers: 2));
    addTearDown(subject.dispose);

    await subject.install();

    expect(handed, isEmpty);
  });

  test('a file the platform could not read is refused', () async {
    final (UpdateController subject, List<File> handed) = await readyWith(null);
    addTearDown(subject.dispose);

    await subject.install();

    expect(handed, isEmpty);
    expect(subject.view, isA<UpdateInstallFailed>());
  });

  test('the channel answer carries the history and the signer count', () {
    final ApkIdentity? parsed = ApkIdentity.fromChannel(<String, Object?>{
      'packageName': 'com.elbotsh.family_quiz',
      'versionCode': 25,
      'signatureSha256': 'bbbb',
      'ownSignatureSha256': 'aaaa',
      'ownSignatureHistory': <String>['aaaa', 'bbbb'],
      'signerCount': 1,
    });

    expect(parsed, isNotNull);
    expect(parsed!.ownSignatureHistory, <String>['aaaa', 'bbbb']);
    expect(parsed.signerCount, 1);
    expect(parsed.isThisApp, isTrue);
  });
}

class _Manifest implements ContentFetcher {
  const _Manifest();

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    final String body = '{"version":"0.2.1","build":25,"apks":{"arm64-v8a":'
        '{"url":"https://example.test/a.apk","sha256":"${'a' * 64}","bytes":4096}}}';
    return Uint8List.fromList(body.codeUnits);
  }
}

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
    final File file = File('${folder.path}/family-quiz-update.apk');
    file.writeAsBytesSync(payload);
    yield UpdateDownloadProgress(received: payload.length, total: payload.length);
    yield UpdateReadyToInstall(file: file, version: version);
  }
}

class _Verifier implements ApkVerifier {
  _Verifier(this.identity);

  final ApkIdentity? identity;

  @override
  Future<ApkIdentity?> inspect(File apk) async => identity;

  @override
  Future<bool> canInstall() async => true;
}

class _Recording implements ApkInstaller {
  _Recording(this.handed);

  final List<File> handed;

  @override
  Future<InstallOutcome> install(File apk) async {
    handed.add(apk);
    return InstallOutcome.started;
  }
}
