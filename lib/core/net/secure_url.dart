/// Whether a URL the app fetches on its own is safe to follow.
///
/// Downloads that start without the player asking (a content pack, an update
/// manifest, an APK) have to travel over TLS, so the scheme must be https.
///
/// Plain http is allowed to loopback only: `localhost`, `127.0.0.1` and `::1`.
/// There is no network between the app and a server on the same machine, so the
/// transport cannot be read or rewritten in between, and the downloader tests
/// run a real local server over plain http. Nothing wider is allowed: no
/// wildcard hosts, no private ranges such as 10.x or 192.168.x. Those travel a
/// real network and need TLS like anything else.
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
