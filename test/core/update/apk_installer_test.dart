import 'dart:io';

import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The installer is the only native step in the update path, so the two answers
/// Android can give are pinned here, along with the promise that anything else is
/// reported rather than swallowed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('family_quiz/installer');
  final File apk = File(
    '/data/user/0/com.elbotsh.family_quiz/files/updates/family-quiz-abc123.apk',
  );

  void answerWith(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      handler,
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  }

  test('the installer screen opening is reported as started', () async {
    MethodCall? seen;
    answerWith((MethodCall call) async {
      seen = call;
      return 'started';
    });

    final InstallOutcome outcome = await const PlatformApkInstaller().install(apk);

    expect(outcome, InstallOutcome.started);
    expect(seen?.method, 'install');
    // The path is the whole message: Android opens whatever file it is given.
    expect((seen?.arguments as Map<Object?, Object?>)['path'], apk.path);
  });

  test('a phone that has not allowed installs says so instead of pretending', () async {
    answerWith((MethodCall call) async => 'needs_permission');

    expect(await const PlatformApkInstaller().install(apk), InstallOutcome.needsPermission);
  });

  test('an answer nobody expected fails loudly with the answer in it', () async {
    answerWith((MethodCall call) async => 'maybe');

    await expectLater(
      const PlatformApkInstaller().install(apk),
      throwsA(
        isA<InstallRefused>().having((InstallRefused e) => e.detail, 'detail', contains('maybe')),
      ),
    );
  });

  test('a native error keeps its own code, so the reason is not lost', () async {
    answerWith((MethodCall call) async {
      throw PlatformException(code: 'missing_apk', message: 'no file at /nope.apk');
    });

    await expectLater(
      const PlatformApkInstaller().install(apk),
      throwsA(
        isA<InstallRefused>()
            .having((InstallRefused e) => e.code, 'code', 'missing_apk')
            .having((InstallRefused e) => e.detail, 'detail', contains('/nope.apk')),
      ),
    );
  });
}
