# The update system

How a new build gets from a GitHub release onto a phone, what each part owns, and
what it refuses to do.

## The cycle, end to end

1. **A tag is pushed** (`v0.2.1`). `.github/workflows/release.yml` checks the tag
   against `pubspec.yaml`, builds the per-ABI APKs and the universal one, checks
   the signing certificate, writes `update.json` from the files it just built, and
   publishes both. A tag that disagrees with pubspec fails the run before
   anything is published.
2. **The app launches** and reads the record it left last time
   (`UpdateStore`). If an install was handed to Android last session and this
   launch is running that build, the row says the update worked
   (`UpdateInstalled`) and clears the record. Then a quiet check runs, at most
   once every ten minutes.
3. **The check** (`UpdateChecker`) fetches `releases/latest/download/update.json`
   over https with a 25 second deadline and parses it (`UpdateManifest`). The
   answer is one of: up to date, an update with the APK for this phone's ABI, or a
   failure with a class (offline, timeout, server, no release yet, unreadable
   manifest, nothing for this device). "Could not check" is never phrased as "you
   are up to date".
4. **The comparison** is by build number. Android refuses an APK whose
   `versionCode` is not greater than the installed one, so a manifest whose
   `build` is not greater is refused before anything is downloaded - even when its
   version name is newer. That pair cost a 24 MB download that could not install.
5. **The download** (`UpdateDownloader`) writes to
   `<app support>/updates/family-quiz-<sha prefix>.apk`, hashing as it goes. A
   dropped transfer keeps its bytes and the next attempt asks for the rest with a
   `Range` header; a `200` answer means the server cannot resume, so the partial
   is replaced and the row says so; a `416` means the bytes on disk are not a
   prefix of what the server has, so they are thrown away and the file is fetched
   again in the same attempt. Pause stops reading and keeps the bytes; cancel
   closes the socket on the spot.
6. **The proof**: the byte count and the SHA-256 must match the manifest, and the
   file must be this app (package id, versionCode not older, signing certificate
   equal to the installed copy's) - asked of Android, because a hash says nothing
   about who built a file.
7. **The install** hands the proven file to Android through `FileProvider`. Two
   answers are possible: the installer screen opened, or this app is not allowed
   to install packages and the settings screen that grants it was opened instead.
   Neither is "installed".
8. **The proof of the install** is the next launch: `confirmPendingInstall()`
   compares the running version with the record written before the installer
   opened. Only that comparison produces `UpdateInstalled`.

## Who owns what

| Piece | File | Owns |
| --- | --- | --- |
| Update source | `lib/core/update/update_source.dart` | The one URL the app reads. |
| Manifest | `update_manifest.dart` | Parsing `update.json`, the `(version, build)` comparison, ABI choice. |
| Version | `version.dart` | Dotted numeric comparison, and refusing what is not a version. |
| Checker | `update_checker.dart` | Fetching, timeouts, failure classes, what the check concluded. |
| Download manager | `update_downloader.dart` | Ranged resume, 200/206/416, retries with backoff, pause/cancel, speed and time left, free-space check, temp cleanup. |
| Download control | `download_control.dart` | The person's hand: pause, resume, cancel. |
| Retry policy | `retry_policy.dart` | How many tries and how long between them. |
| Verification | `update_downloader.dart` (hash) + `apk_identity.dart` (identity) | Size, SHA-256, package id, versionCode, signing certificate. |
| Storage | `update_store.dart` | The record that survives a launch: last check, last known release, pending install. Atomic write, tolerant read. |
| Installer | `apk_installer.dart` + `MainActivity.kt` | The native seam: `install`, `verify`, `canInstall`. |
| Controller | `lib/features/update/update_controller.dart` | The one authoritative state, the transition guard, request generations, the throttle, the install proof. |
| State machine | `update_state.dart` | The thirteen phases and the moves allowed between them. |
| Panel | `lib/features/update/update_section.dart` | What a person reads and the buttons they press. |
| Content | `lib/core/content/*`, `lib/features/update/content_updater.dart` | A separate system: one pack at a time, never under an open round. |

## The rules the code enforces

- One authoritative state. Nothing but `UpdateController` decides what the row
  says, and every change is checked against the transition table. An illegal move
  asserts in tests and is refused with a log line on a phone.
- One request at a time, and an answer only counts for the request that asked.
  Every check, download and install takes a generation number; a step that comes
  back with an older number is dropped. A slow launch check cannot land on top of
  a newer answer.
- Nothing is claimed before it is proven. "Ready" means the size, hash and
  identity all passed. "Installed" means a later launch is running the new build.
- A failure names its class, and the row offers the recovery that can work:
  network (retry, continues from what arrived), corrupt (fetch again from zero),
  no space (free space; no automatic retry, because waiting creates none),
  unreadable manifest (try later), incompatible device (stop offering).
- A partial download is the work already paid for. It is deleted only when it is
  proven wrong.
- The update row never blocks play. It is a section on the home screen; a failed
  optional update leaves the game exactly as it was.

## What is deliberately not here

- No background download service. Downloads run while the app is in the
  foreground; leaving the app pauses the transfer at the next chunk and the bytes
  stay on disk. The row never claims a download is running in the background.
- No signature of the manifest itself. The manifest arrives over TLS from a fixed
  GitHub release URL, and the APK's own signature is checked against the installed
  copy, which is the check Android would make anyway. Signing `update.json` is
  worth doing later; it needs a key the app ships with, and a migration plan for
  the builds already out.
- No auto-install. Android's installer always needs the person's tap.
