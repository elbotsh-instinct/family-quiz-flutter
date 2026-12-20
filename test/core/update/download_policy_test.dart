import 'package:family_quiz/core/update/download_policy.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rule that decides whether the app may spend somebody's data.
///
/// The decision: download by itself over Wi-Fi, never on mobile data, and ask
/// before installing. The rule is a value so it can be read and tested without a
/// phone; the phone's answer comes from the platform and is not faked here.
void main() {
  group('starting without being asked', () {
    const DownloadPolicy policy = DownloadPolicy();

    test('Wi-Fi is the only connection it may spend unasked', () {
      expect(policy.mayStartWithoutAsking(NetworkKind.wifi), isTrue);
      expect(
        policy.mayStartWithoutAsking(NetworkKind.mobile),
        isFalse,
        reason: 'this is the whole point: 46 megabytes on his data is not a surprise he wants',
      );
      expect(policy.mayStartWithoutAsking(NetworkKind.none), isFalse);
      expect(
        policy.mayStartWithoutAsking(NetworkKind.other),
        isFalse,
        reason: 'a transport the app cannot name is not one it may spend on',
      );
    });

    test('a person who turned it off gets asked every time', () {
      const DownloadPolicy off = DownloadPolicy(autoOnWifi: false);
      expect(off.mayStartWithoutAsking(NetworkKind.wifi), isFalse);
    });
  });

  group('running at all', () {
    const DownloadPolicy policy = DownloadPolicy();

    test('a tap may download on mobile data - it is his phone and his money', () {
      expect(policy.mayRun(NetworkKind.mobile), isTrue);
      expect(policy.mayRun(NetworkKind.wifi), isTrue);
    });

    test('no connection is no download, whoever asked', () {
      expect(policy.mayRun(NetworkKind.none), isFalse);
    });
  });

  group('what the row says while it waits', () {
    const DownloadPolicy policy = DownloadPolicy();

    test('mobile says why it is not downloading, in the connection he owns', () {
      expect(policy.waitingLine(NetworkKind.mobile), contains('بيانات الموبايل'));
      expect(policy.waitingLine(NetworkKind.mobile), contains('واي فاي'));
    });

    test('no connection does not blame the app', () {
      expect(policy.waitingLine(NetworkKind.none), contains('مفيش نت'));
    });

    test('anything else is a plain request for a tap', () {
      expect(policy.waitingLine(NetworkKind.wifi), contains('إذنك'));
    });
  });
}
