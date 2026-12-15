import 'dart:ffi' show Abi;

/// The ABI of the phone the app is running on, as the release names them.
String? nativeAbiName() {
  return switch (Abi.current()) {
    Abi.androidArm64 => 'arm64-v8a',
    Abi.androidArm => 'armeabi-v7a',
    Abi.androidX64 => 'x86_64',
    _ => null,
  };
}
