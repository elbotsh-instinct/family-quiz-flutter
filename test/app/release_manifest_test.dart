import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards on the parts of the Android side that no Dart test can execute.
///
/// These exist because the release APK shipped without the INTERNET permission:
/// Flutter's template declares it only in the debug manifest, so every network
/// call in the app - the update check and the content pack - would have failed
/// on the phone while passing every test here. Nothing in the Dart test suite can
/// see a manifest, so the manifest is read as a file instead.
void main() {
  final String manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final String paths = File('android/app/src/main/res/xml/update_paths.xml').readAsStringSync();
  final String activity = File(
    'android/app/src/main/kotlin/com/elbotsh/family_quiz/MainActivity.kt',
  ).readAsStringSync();
  final String home = File('lib/features/home/home_screen.dart').readAsStringSync();

  group('the release manifest', () {
    test('asks for the network, in the release manifest and not only in debug', () {
      expect(manifest, contains('android.permission.INTERNET'));
      // The debug manifest is a different file, and having it there proves
      // nothing about what a person installs.
      expect(File('android/app/src/debug/AndroidManifest.xml').existsSync(), isTrue);
    });

    test('asks for the right to install a package', () {
      expect(manifest, contains('android.permission.REQUEST_INSTALL_PACKAGES'));
    });

    test('exposes the update folder through a FileProvider', () {
      expect(manifest, contains('androidx.core.content.FileProvider'));
      expect(manifest, contains(r'android:authorities="${applicationId}.fileprovider"'));
      expect(manifest, contains('android.support.FILE_PROVIDER_PATHS'));
      expect(manifest, contains('@xml/update_paths'));
    });
  });

  group('the native side and the Dart side agree', () {
    test('the provider authority is the one MainActivity builds', () {
      // MainActivity asks for "$packageName.fileprovider"; the manifest says
      // "${applicationId}.fileprovider". They are the same string at runtime
      // only while both end in ".fileprovider".
      expect(activity, contains(r'"$packageName.fileprovider"'));
      expect(manifest, contains('.fileprovider"'));
    });

    test('the channel name is the one the Dart installer calls', () {
      expect(activity, contains('family_quiz/installer'));
      expect(
        File('lib/core/update/apk_installer.dart').readAsStringSync(),
        contains('family_quiz/installer'),
      );
    });

    test('the provider exposes the folder the updater downloads into', () {
      // Both sides name the same directory: files/updates. If either moves, the
      // install fails with a security exception at the moment someone taps.
      expect(home, contains('/updates'));
      expect(paths, contains('<files-path'));
      expect(paths, contains('path="updates/"'));
    });
  });
}
