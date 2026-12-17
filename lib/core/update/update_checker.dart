import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:family_quiz/core/content/content_pack_store.dart'
    show ContentFetcher, ContentPackException;
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:material_ui/material_ui.dart';

/// Why a check did not complete.
///
/// The screen says one line either way, but the reason decides what the person
/// should do next and whether pressing the button again can help: a release that
/// has not been published yet is not a network fault, and a 500 from GitHub is
/// not something the phone can fix by waiting for signal.
enum UpdateCheckFailure {
  /// Nothing answered. Retrying when the phone has signal can work.
  offline,

  /// Something answered, too slowly. Retrying can work.
  timeout,

  /// The server answered with a status that is not a manifest.
  server,

  /// No release is published at the address the app reads. Retrying changes
  /// nothing until a release exists.
  notFound,

  /// A manifest arrived and could not be trusted.
  badManifest,

  /// The release has nothing this phone can install.
  unsupportedDevice,
}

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
  const UpdateUpToDate({required this.current, required this.latest, this.latestBuild = 0});

  final AppVersion current;
  final AppVersion latest;
  final int latestBuild;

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
    this.build = 0,
    this.notes,
    this.publishedAt,
  });

  final AppVersion current;
  final AppVersion latest;

  /// The Android `versionCode` of the offered release.
  final int build;

  final UpdateAsset asset;

  /// The ABI the asset is for, or null when it is the universal build.
  final String? abi;

  /// What is new, when the release says, grouped.
  final ReleaseNotes? notes;

  /// When the release was published, when the manifest says.
  final DateTime? publishedAt;

  /// Whole megabytes, rounded up, because a download is quoted in whole MB.
  int get megabytes => (asset.bytes / (1024 * 1024)).ceil();

  @override
  String get message => 'في نسخة جديدة $latest · $megabytes ميجا';
}

/// The check did not complete. Never phrased as being up to date.
class UpdateCheckFailed extends UpdateCheck {
  const UpdateCheckFailed(
    this.reason, {
    this.detail,
    this.kind = UpdateCheckFailure.offline,
  });

  /// The technical cause, kept for tests and logs. It can be an English
  /// exception from dart:io, so it is never put in front of a person.
  final String reason;

  final String? detail;

  /// Which kind of failure this is, for the recovery advice and the logs.
  final UpdateCheckFailure kind;

  /// Whether pressing the button again can plausibly work.
  bool get retryable =>
      kind == UpdateCheckFailure.offline ||
      kind == UpdateCheckFailure.timeout ||
      kind == UpdateCheckFailure.server;

  @override
  String get message => 'مش قادرين نتأكد من التحديث: $reason';
}

/// Asks the release where the newest APK is and decides what to do about it.
class UpdateChecker {
  const UpdateChecker({
    required this.fetcher,
    required this.manifestUrl,
    required this.current,
    this.currentBuild = 0,
    this.abi,
    this.timeout = const Duration(seconds: 25),
  });

  final ContentFetcher fetcher;
  final Uri manifestUrl;

  /// The version of the app that is running, from `AppInfo`.
  final AppVersion current;

  /// The Android `versionCode` of the app that is running, from `AppInfo.build`.
  /// Zero only where there is no build to speak of (a test, the web build).
  final int currentBuild;

  /// This phone's ABI, from [currentAbiName]. Null means the universal build.
  final String? abi;

  /// How long the manifest request may take. A check that hangs leaves the row
  /// saying "searching" forever, which is the same as a broken button.
  final Duration timeout;

  Future<UpdateCheck> check() async {
    final Uint8List bytes;
    try {
      bytes = await fetcher.fetch(manifestUrl).timeout(timeout);
    } on TimeoutException catch (error) {
      return UpdateCheckFailed(
        'السيرفر بطيء ومردّش في الوقت',
        detail: '$error',
        kind: UpdateCheckFailure.timeout,
      );
    } on ContentPackException catch (error) {
      return _fromFetchFailure(error);
    } on Object catch (error) {
      return UpdateCheckFailed('الشبكة مش واصلة', detail: '$error');
    }
    final UpdateManifest manifest;
    try {
      manifest = UpdateManifest.parse(utf8.decode(bytes), origin: manifestUrl.toString());
    } on Object catch (error) {
      return UpdateCheckFailed(
        'ملف التحديث مش مفهوم',
        detail: '$error',
        kind: UpdateCheckFailure.badManifest,
      );
    }
    // The comparison is (version, build). A manifest whose build is not newer is
    // refused here, before a byte is downloaded: the name alone once offered a
    // release Android then answered with INSTALL_FAILED_VERSION_DOWNGRADE.
    if (!manifest.isNewerThan(current: current, currentBuild: currentBuild)) {
      return UpdateUpToDate(
        current: current,
        latest: manifest.version,
        latestBuild: manifest.build,
      );
    }
    final UpdateAsset? asset = manifest.assetFor(abi);
    if (asset == null) {
      return const UpdateCheckFailed(
        'مفيش نسخة تنفع للموبايل ده',
        kind: UpdateCheckFailure.unsupportedDevice,
      );
    }
    return UpdateAvailable(
      current: current,
      latest: manifest.version,
      build: manifest.build,
      asset: asset,
      abi: manifest.apks[abi ?? UpdateManifest.universal] == asset ? abi : null,
      notes: manifest.notes,
      publishedAt: manifest.publishedAt,
    );
  }

  UpdateCheckFailed _fromFetchFailure(ContentPackException error) {
    final int? status = error.status;
    if (status == 404 || status == 410) {
      return UpdateCheckFailed(
        'مفيش إصدار منشور لسه',
        detail: '$error',
        kind: UpdateCheckFailure.notFound,
      );
    }
    if (status != null) {
      return UpdateCheckFailed(
        'السيرفر رد بـ $status ومش قادرين نكمّل',
        detail: '$error',
        kind: UpdateCheckFailure.server,
      );
    }
    if (error.cause is TimeoutException) {
      return UpdateCheckFailed(
        'السيرفر وقف يبعت في النص',
        detail: '$error',
        kind: UpdateCheckFailure.timeout,
      );
    }
    return UpdateCheckFailed('الشبكة مش واصلة', detail: '$error');
  }
}
