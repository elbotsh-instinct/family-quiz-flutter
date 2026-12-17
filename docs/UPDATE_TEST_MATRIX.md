# The update test matrix

The twenty-four scenarios the phase names, where each one is tested, and whether
it is simulated or was run on a device.

**Read this first.** Every row below is *simulated*: a real socket on loopback, real
files on disk, a real widget tree. No row was run on a phone, because the machine
that produced this phase has no Android device, no emulator with KVM and no
Android SDK. The native seam (`MainActivity.kt`: `install`, `verify`,
`canInstall`) is code-reviewed and not compiled here, and the JVM available is 11
where AGP 8 needs 17. Anything that can only be proven on a phone is listed at the
bottom as unproven rather than counted as passing.

## Scenarios

| # | Scenario | Test | Where | Kind |
| --- | --- | --- | --- | --- |
| 1 | No internet | `1 no internet: a check fails and never claims to be current` | `test/features/update/update_scenarios_test.dart` | simulated (SocketException) |
| 2 | Very slow network | `2 a very slow network: the manifest times out instead of hanging` | same | simulated (clock) |
| 3a | Drop at 10% | `3a a drop at 10 percent keeps the bytes and continues` | same | simulated (raw socket cut) |
| 3b | Drop at 50% | `3b … 50 percent …` | same | simulated |
| 3c | Drop at 99% | `3c … 99 percent …` | same | simulated |
| 4 | App killed during download | `4 the app is killed during a download: what arrived is on disk` | same | simulated (cut + partial left) |
| 5 | Restart with a partial | `5 a restart with a partial continues from it` | same | simulated (real file, real Range) |
| 6 | Corrupt APK | `6 a corrupt APK is refused and never becomes ready` | same | simulated |
| 7 | SHA-256 mismatch | `7 a SHA-256 mismatch is a corrupt file, not a network story` | same | simulated |
| 8 | Not enough storage | `8 not enough storage fails with the space line and is not retried` | same | simulated (free-space seam) |
| 9 | Install permission refused | `9 install permission refused is reported with the way to fix it` | same | simulated (fake installer) |
| 10 | Person cancels the install | `10 the person cancels the install: the proven file is kept` | same | simulated |
| 11 | Repeated taps | `11 repeated taps do not start two downloads` | same | simulated |
| 12 | Newer release appears mid-download | `12 a newer release appearing mid-download cannot mix two versions` | same | simulated |
| 13 | Corrupt update.json | `13 a corrupt update.json is refused, and says the file is unreadable` | same | simulated |
| 14 | Download URL gone | `14 the download URL is gone: 404 is its own answer` | same | simulated (404) |
| 15 | Unexpected server response | `15 an unexpected server response is a failure, not a file` | same | simulated (503) |
| 16 | Connection timeout | `16 a connection that never answers is cut at the total timeout` | same | simulated |
| 17 | Update from an old version | `17 an update from an old version ends ready and then installed` | same | simulated |
| 18 | Settings and saved nights survive | `18 the family settings and a saved night survive an update` | same | simulated (files on disk) |
| 19 | Content update fails during a round | `19 a content failure while a round is open changes nothing` + `an open round stops the pack before anything is downloaded` | same, `content_updater_guard_test.dart` | simulated |
| 20 | Crash during verification | `20 a crash during verification: the whole file is hashed, not re-requested` | same | simulated |
| 21 | Server ignores Range | `21 a server that ignores Range restarts cleanly and says so` | same | simulated (200 to a Range request) |
| 22 | App ↔ Android settings | `22 coming back from settings re-reads the permission` | same | simulated (resume callback) |
| 23 | Open the game after installing | `23 opening the game after installing a new version says it worked` | same | simulated (record + relaunch) |
| 24 | Incompatible file | `24 an APK for something else is refused before Android sees it` | same | simulated (fake package manager) |

## The other update tests

| File | What it holds |
| --- | --- |
| `test/core/update/update_defects_repro_test.dart` | The four defects found in the review, written so they failed on the old tree: build number ignored, a stale check overwriting a newer one, 416 as a dead end, no throttle. |
| `test/core/update/update_state_test.dart` | The transition table: every phase has a row, `installed` is only reachable from a proven step, a download cannot claim to be current. |
| `test/core/update/update_checker_test.dart` | Parsing, comparison, ABI fallback, failure classes. |
| `test/core/update/update_downloader_test.dart` | Progress, verifying between the last byte and ready, corrupt and short files, retry, network errors. |
| `test/core/update/update_resume_test.dart` | Real HTTP: resume after a drop, a server that ignores Range, stale partial cleanup, a complete file hashed without the network. |
| `test/core/update/apk_installer_test.dart` | The two answers Android can give, and an unexpected one. |
| `test/features/update/update_lifecycle_test.dart` | The identity gate, pause and cancel, the install proof, the return from settings, the last-check stamp. |
| `test/features/update/update_section_test.dart` | The panel: what it says in each state, what each button does, and that it never claims an install. |
| `test/features/update/update_adversarial_test.dart` | The old attack cases, still green: truncated transfer, wrong size, impostor file, downgrade, unreachable manifest. |
| `test/features/update/content_updater_guard_test.dart` | One pack at a time, no activation under an open round, quiet failures, a late answer after dispose. |
| `test/features/update/apk_opener_test.dart` | Stalled body, trickling body, a redirect that leaves https. |
| `test/release/make_update_json_test.dart` | The manifest writer: tag against pubspec, missing APK, empty APK, no build number. |
| `test/visual/update_panel_shots_test.dart` | Renders every state at 412x915 and, with `--dart-define=SHOT_DIR=…`, writes the PNGs. |

## Commands

    dart analyze --fatal-infos
    flutter test test/core/update
    flutter test test/features/update
    flutter test test/release
    flutter test test/visual/update_panel_shots_test.dart --dart-define=SHOT_DIR=/tmp/shots
    flutter test

## One defect that was reported and then explained

A test that drove the downloader through the real `httpOpener` got
`HttpException: HTTP 400` while its loopback server recorded no request at all.
It looked like a download defect and was carried as open until it was closed.

It was the harness. `flutter_test` installs an `HttpOverrides` that answers every
request with a fake 400 and never opens a connection, which is exactly why the
server saw nothing. `test/features/update/update_real_socket_test.dart` proves
both halves: with the override in place the same opener gets a 400 and a plain
`ServerSocket` receives zero bytes; with `HttpOverrides.global = null` the bytes
arrive, a full download ends in a verified file, and a resume sends
`Range: bytes=5000-` that the server records. Any future test that needs a real
socket must clear the override first.

## What is not proven here

| Item | Why | What would prove it |
| --- | --- | --- |
| The installer opening on a real phone | No device or emulator. | Install a build, press install, watch the system installer appear. |
| The permission screen and the return from it | No device. The Dart side is tested with a fake. | Refuse the permission, be sent to settings, allow it, come back, press install. |
| The signing-certificate comparison | `MainActivity.kt` is not compiled here. | Build the APK, install, then hand it a differently-signed file and confirm the refusal. |
| Real download speed over a mobile network | Loopback has no latency. | One download on the family's phone on mobile data. |
| A real process kill mid-download | Simulated with a truncated transfer and a partial file. | Kill the app from the recents screen mid-download and reopen it. |
| The panel on the actual tablet | Rendered at 412x915 from the widget tree. | Look at it on the S10 Lite. |
