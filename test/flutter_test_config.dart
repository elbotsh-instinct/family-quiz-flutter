import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before every test file in this directory.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  _stubAudioPlugin();
  await testMain();
}

/// Answers the audioplayers channels, which have no implementation in a test.
///
/// A screen that touches sound opens the plugin's global channel, and an
/// unanswered channel throws `MissingPluginException` from an async stream:
/// that error fails the whole test before the assertion it was written for, so
/// a golden guard could go red for a reason that has nothing to do with the
/// screen. The per-player channels carry a random uuid and cannot be stubbed by
/// name; the app already catches those, and this covers the two that are fixed.
void _stubAudioPlugin() {
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final String name in <String>[
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
  ]) {
    messenger.setMockMethodCallHandler(MethodChannel(name), (MethodCall call) async => null);
  }
}
