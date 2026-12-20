import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';

/// What the phone is on, as far as a download is concerned.
///
/// Four answers and no more. `other` exists so an unrecognised transport is not
/// silently treated as Wi-Fi: a connection the app cannot name is not one it
/// may spend without being asked.
enum NetworkKind { wifi, mobile, other, none }

/// Where the answer comes from. The app asks Android; a test asks this.
abstract interface class NetworkStatus {
  Future<NetworkKind> current();
}

/// The real answer, through the platform plugin.
///
/// `connectivity_plus` asks the OS. It is a plugin rather than a switch here
/// because "is this Wi-Fi" is a fact the operating system owns: an app that
/// guesses, or that carries a flag somebody can flip, will eventually download
/// 46 megabytes on somebody's data and be right about nothing.
class PlatformNetworkStatus implements NetworkStatus {
  const PlatformNetworkStatus();

  @override
  Future<NetworkKind> current() async {
    final List<ConnectivityResult> results = await Connectivity().checkConnectivity();
    if (results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet) ||
        results.contains(ConnectivityResult.vpn)) {
      // A VPN over Wi-Fi is still Wi-Fi underneath, and the alternative is
      // refusing to download for anyone who runs one.
      return NetworkKind.wifi;
    }
    if (results.contains(ConnectivityResult.mobile)) {
      return NetworkKind.mobile;
    }
    if (results.contains(ConnectivityResult.none) || results.isEmpty) {
      return NetworkKind.none;
    }
    return NetworkKind.other;
  }
}

/// When the app may start a download without being asked.
///
/// The decision behind it: downloading on its own over Wi-Fi, never on mobile
/// data, and asking before it installs. The rule lives here rather than in the
/// screen so the two cannot disagree, and so it can be read without a phone.
@immutable
class DownloadPolicy {
  const DownloadPolicy({this.autoOnWifi = true});

  /// Whether an update that is offered may start by itself on an unmetered
  /// connection. Off means every download waits for a tap.
  final bool autoOnWifi;

  /// Whether a download may start with nobody watching.
  bool mayStartWithoutAsking(NetworkKind kind) => autoOnWifi && kind == NetworkKind.wifi;

  /// Whether a download may run at all. Mobile data is allowed when the person
  /// tapped - it is their phone and their money, and the offer shows the size -
  /// but it is never started by the app.
  bool mayRun(NetworkKind kind) => kind != NetworkKind.none;

  /// The line shown beside a download that is waiting for a network. It names
  /// the connection rather than the word "network", because that is the part a
  /// person can act on.
  String waitingLine(NetworkKind kind) => switch (kind) {
    NetworkKind.mobile => 'مستنيين واي فاي · التحميل مش هينزل على بيانات الموبايل',
    NetworkKind.none => 'مفيش نت دلوقتي · هنكمّل أول ما يرجع',
    _ => 'مستنيين إذنك تبدأ التحميل',
  };

  @override
  String toString() => 'DownloadPolicy(autoOnWifi: $autoOnWifi)';
}
