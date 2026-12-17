import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// What Android says a package file is.
///
/// The SHA-256 in the manifest proves the bytes are the ones the release
/// described. It says nothing about who built them: a replaced release asset
/// with a fresh hash passes every check the app can do in Dart. This is the part
/// only the platform can answer - package id, versionCode, and the signing
/// certificate - and it is asked before the file is handed to the installer.
@immutable
class ApkIdentity {
  const ApkIdentity({
    required this.packageName,
    required this.versionCode,
    required this.signatureSha256,
    this.ownSignatureSha256,
    this.ownSignatureHistory = const <String>[],
    this.signerCount = 1,
  });

  /// The package id inside the APK, e.g. `com.elbotsh.family_quiz`.
  final String packageName;

  /// The APK's `versionCode`.
  final int versionCode;

  /// SHA-256 of the APK's signing certificate, lowercase hex.
  final String signatureSha256;

  /// SHA-256 of the certificate this app is installed with, when the platform
  /// could tell. Equal certificates are the only case Android will install over.
  final String? ownSignatureSha256;

  /// Every certificate this app has been signed with, newest first, as Android
  /// reports it for a rotated key. Empty when the platform did not send it.
  final List<String> ownSignatureHistory;

  /// How many signers the APK itself carries. Android requires every one of them
  /// to be present on the installed app, which is a different scheme from a
  /// single rotated key and is not something this app ships.
  final int signerCount;

  /// Whether this file may be installed over the running app, by Android's own
  /// rule: the same certificate, or a key that is in the running app's rotation
  /// history. An unreadable own signature is a refusal, not a pass - a
  /// verification that could not be performed must never read as success.
  bool get isThisApp {
    final String? own = ownSignatureSha256;
    if (own == null) {
      return false;
    }
    if (signerCount > 1) {
      return false;
    }
    if (signatureSha256 == own) {
      return true;
    }
    return ownSignatureHistory.contains(signatureSha256);
  }

  static ApkIdentity? fromChannel(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? packageName = raw['packageName'];
    final Object? versionCode = raw['versionCode'];
    final Object? signature = raw['signatureSha256'];
    if (packageName is! String || versionCode is! int || signature is! String) {
      return null;
    }
    final Object? own = raw['ownSignatureSha256'];
    final Object? history = raw['ownSignatureHistory'];
    final Object? signers = raw['signerCount'];
    return ApkIdentity(
      packageName: packageName,
      versionCode: versionCode,
      signatureSha256: signature,
      ownSignatureSha256: own is String ? own : null,
      ownSignatureHistory: history is List
          ? history.whereType<String>().toList(growable: false)
          : const <String>[],
      signerCount: signers is int && signers > 0 ? signers : 1,
    );
  }
}

/// Reads a package file's identity, and answers whether this app may install
/// packages at all.
///
/// An interface so a test can stand in for the platform, and so the controller
/// never talks to a channel directly.
abstract class ApkVerifier {
  /// Null when the file is not a readable Android package.
  Future<ApkIdentity?> inspect(File apk);

  /// Whether the "install unknown apps" allowance is on for this app.
  Future<bool> canInstall();
}

/// The real one: a method channel into MainActivity, which owns PackageManager.
class PlatformApkVerifier implements ApkVerifier {
  const PlatformApkVerifier({this.channel = const MethodChannel('family_quiz/installer')});

  final MethodChannel channel;

  @override
  Future<ApkIdentity?> inspect(File apk) async {
    try {
      final Object? answer = await channel.invokeMethod<Object?>('verify', <String, Object?>{
        'path': apk.path,
      });
      return ApkIdentity.fromChannel(answer);
    } on PlatformException catch (error) {
      debugPrint('update: could not read the package identity (${error.code})');
      return null;
    } on MissingPluginException {
      // A build without the native side (a test host, the web): there is no
      // identity to check, and refusing every install would be worse.
      return null;
    }
  }

  @override
  Future<bool> canInstall() async {
    try {
      return await channel.invokeMethod<bool>('canInstall') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return true;
    }
  }
}
