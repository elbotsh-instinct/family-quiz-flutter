import 'dart:io';

import 'package:flutter/services.dart';

/// What Android did with the file it was handed.
///
/// There is no "installed" here on purpose: the system installer takes over the
/// screen, the person taps, and the app is replaced. Nothing in this process can
/// see that finish, so nothing in this process may claim it.
enum InstallOutcome {
  /// The installer screen is up. Whether the install is completed is the
  /// person's next tap, not ours to report.
  started,

  /// This app is not allowed to install packages yet. The one settings screen
  /// that fixes it was opened instead of failing quietly.
  needsPermission,
}

/// The file could not be handed to the installer, and the reason has a name.
class InstallRefused implements Exception {
  const InstallRefused(this.code, this.detail);

  final String code;
  final String detail;

  @override
  String toString() => 'InstallRefused($code): $detail';
}

/// Hands a downloaded APK to Android's installer.
///
/// Flutter cannot start an install intent itself. The alternative was a package
/// that wraps twenty lines of Intent, so the twenty lines live in MainActivity
/// and this is the seam a test can stand in for.
abstract class ApkInstaller {
  Future<InstallOutcome> install(File apk);
}

/// The real one: a method channel into MainActivity, which owns the Intent.
class PlatformApkInstaller implements ApkInstaller {
  const PlatformApkInstaller({this.channel = const MethodChannel('family_quiz/installer')});

  final MethodChannel channel;

  @override
  Future<InstallOutcome> install(File apk) async {
    final String answer;
    try {
      answer =
          await channel.invokeMethod<String>('install', <String, Object?>{'path': apk.path}) ?? '';
    } on PlatformException catch (error) {
      throw InstallRefused(error.code, error.message ?? error.code);
    }
    return switch (answer) {
      'started' => InstallOutcome.started,
      'needs_permission' => InstallOutcome.needsPermission,
      _ => throw InstallRefused('unknown_answer', 'the installer answered "$answer"'),
    };
  }
}
