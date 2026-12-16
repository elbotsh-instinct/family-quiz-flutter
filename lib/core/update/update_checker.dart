import 'dart:convert';
import 'dart:typed_data';
import 'package:family_quiz/core/app_info.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:material_ui/material_ui.dart';


/// What the update check found. Three outcomes, and the third one exists
/// because "could not check" is not "up to date": the first is reassuring, the
/// last one has to say so in words a person can act on.
@immutable
sealed class UpdateCheck {
  const UpdateCheck();

  /// Arabic line for the screen. Every outcome has one, so no path is silent.
  String get message;
}

/// The app is the newest version.
class UpdateUpToDate extends UpdateCheck {
  const UpdateUpToDate({required this.current, required this.latest});

  final AppVersion current;
  final AppVersion latest;

  @override
  String get message => 'أنت على آخر نسخة ($current)';
}

/// A newer version exists, with the APK this phone should download.
class UpdateAvailable extends UpdateCheck {
  const UpdateAvailable({
    required this.current,
    required this.latest,
    required this.asset,
    required this.abi,
  });

  final AppVersion current;
  final AppVersion latest;
  final UpdateAsset asset;

  /// The ABI the asset is for, or null when it is the universal build.
  final String? abi;

  /// Whole megabytes, rounded up, because a download is quoted in whole MB.
  int get megabytes => (asset.bytes / (1024 * 1024)).ceil();

  @override
  String get message => 'في نسخة جديدة $latest · $megabytes ميجا';
}

/// The check did not complete. Never phrased as being up to date.
class UpdateCheckFailed extends UpdateCheck {
  const UpdateCheckFailed(this.reason, {this.detail});

  /// The technical cause, kept for tests and logs. It can be an English
  /// exception from dart:io, so it is never put in front of a person.

  final String reason;

  final String? detail;

  @override
  String get message => 'مش قادرين نتأكد من التحديث: $reason';
}

/// Asks the release where the newest APK is and decides what to do about it.
class UpdateChecker {
  const UpdateChecker({
    required this.fetcher,
    required this.manifestUrl,
    required this.current,
    this.abi,
    this.currentBuild,
  });

  final ContentFetcher fetcher;
  final Uri manifestUrl;

  /// The version of the app that is running, from `AppInfo`.
  final AppVersion current;

  /// This phone's ABI, from [currentAbiName]. Null means the universal build.
  final String? abi;

  /// The installed build number, from `AppInfo.build`.
  ///
  /// Android orders installs by versionCode and refuses a lower one with "App
  /// not installed" - the same message as a signature clash. So an update is
  /// only offered when the manifest's build number is greater than this one; a
  /// manifest without a build number falls back to the version-name comparison
  /// it has always used.
  final int? currentBuild;

  Future<UpdateCheck> check() async {
    final Uint8List bytes;
    try {
      bytes = await fetcher.fetch(manifestUrl);
    } on Object catch (error) {
      return UpdateCheckFailed('الشبكة مش واصلة', detail: '$error');
    }
    final UpdateManifest manifest;
    try {
      manifest = UpdateManifest.parse(utf8.decode(bytes), origin: manifestUrl.toString());
    } on Object catch (error) {
      return UpdateCheckFailed('ملف التحديث مش مفهوم', detail: '$error');
    }
    final int? installed = currentBuild ?? int.tryParse(AppInfo.build);
    final int? offered = manifest.build;
    if (installed != null && offered != null) {
      // Android's ordering, which is the one the install actually goes through.
      if (offered <= installed) {
        return UpdateUpToDate(current: current, latest: manifest.version);
      }
    } else if (!(manifest.version > current)) {
      return UpdateUpToDate(current: current, latest: manifest.version);
    }
    final UpdateAsset? asset = manifest.assetFor(abi);
    if (asset == null) {
      return const UpdateCheckFailed('مفيش نسخة تنفع للموبايل ده');
    }
    return UpdateAvailable(
      current: current,
      latest: manifest.version,
      asset: asset,
      abi: manifest.apks[abi ?? UpdateManifest.universal] == asset ? abi : null,
    );
  }
}
