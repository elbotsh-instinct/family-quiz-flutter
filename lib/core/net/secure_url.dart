/// Whether a URL the app fetches on its own is safe to follow.
///
/// Downloads that start without the player asking (a content pack, an update
/// manifest, an APK) have to travel over TLS. Plain http is allowed only to the
/// machine itself, which is what a local test server uses and nothing a network
/// attacker can reach.
bool isSecureDownloadUrl(Uri url) {
  switch (url.scheme) {
    case 'https':
      return true;
    case 'http':
      final String host = url.host;
      return host == 'localhost' || host == '127.0.0.1' || host == '::1';
    default:
      return false;
  }
}
