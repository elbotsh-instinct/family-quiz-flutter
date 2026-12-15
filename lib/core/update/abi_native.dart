import 'dart:ffi' show Abi;

/// The ABI of the phone the app is running on, as the release names them.
///
/// `dart:ffi`'s [Abi.current] answers this with no platform channel and no
/// native code. Split out from `update_manifest.dart` behind a conditional
/// import so the web build never has to compile `dart:ffi`, which does not
/// exist there.
String? nativeAbiName() {
  return switch (Abi.current()) {
    Abi.androidArm64 => 'arm64-v8a',
    Abi.androidArm => 'armeabi-v7a',
    Abi.androidX64 => 'x86_64',
    _ => null,
  };
}
