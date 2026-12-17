# Releasing a new version

Everything a release needs, in the order it happens, and the three ways it refuses
to happen.

## 1. Bump the version, in one place

`pubspec.yaml`:

```yaml
version: 0.2.2+2025
```

`0.2.2` is the version name a person sees; `2025` is the Android `versionCode` and it
**must go up on every release**. Android refuses an APK whose code is not greater
than the installed one, and the app itself refuses to offer one
(`UpdateManifest.isNewerThan`). `lib/core/app_info.dart` reads both from the build,
and `test/core/app_info_test.dart` fails if they drift.

`android/gradle.properties` carries `force-version-code-ignoring-abi=true`, so all
four APKs of a release carry this one number instead of `build*1000+abi` on the
split ones. That is the invariant the release compares, and it is why the number in
pubspec is the number on the phone.

## 2. Push a tag that matches

```bash
git tag v0.2.2
git push origin v0.2.2
```

The tag is checked against `pubspec.yaml` by `tools/release/make_update_json.sh`
before anything is written. A `v0.2.1` tag on a `0.2.0` pubspec fails the run: a
release that publishes a manifest saying `0.2.0` is a release no phone ever
downloads.

## 3. What the workflow does

`.github/workflows/release.yml`, on a tag:

1. unpacks the signing keystore from `ANDROID_SIGNING_BUNDLE_B64` and fails if the
   secret is empty or the keystore is missing;
2. `flutter pub get`, `dart analyze --fatal-infos`, `flutter test` (the JSON report
   is turned into named annotations, so a red run says which test failed);
3. builds the per-ABI APKs and the universal one, with `APP_VERSION` and
   `APP_BUILD` passed in from pubspec;
4. verifies every APK's signing certificate against `RELEASE_CERT_SHA256` and
   fails on a mismatch, because a differently-signed APK cannot install over the
   copy already on the phone;
5. reads the `versionCode` out of the built APKs and refuses to go on unless it is
   above every versionCode already published
   (`tools/release/check_version_code_floor.sh`). The floor is discovered from the
   published releases' `update.json` files, plus a hard floor of `2024`, which
   v0.2.0 shipped at before the manifest carried a `build`. Both numbers are
   printed as annotations on every run;
6. writes `update.json` with `tools/release/make_update_json.sh` from the files it
   just built - version, build, `publishedAt`, size and SHA-256 per ABI;
7. publishes the release with the four APKs and `update.json`.

The manifest is generated, never typed: every number in it comes from a file on
disk.

## 4. Testing the pipeline without publishing

```bash
gh workflow run release.yml -f publish=false
```

A manual run builds, tests, writes the manifest and uploads it as the
`release-dry-run` artifact. Nothing is published, no phone sees anything. Publishing
from a manual run takes `-f publish=true`.

## 5. What fails a release, on purpose

| Failure | Why it stops |
| --- | --- |
| Tag ≠ pubspec version | The manifest would advertise a version that is not the one built. |
| Missing `ANDROID_SIGNING_BUNDLE_B64` | The APK would be debug-signed and every installed phone would reject it. |
| A certificate that is not the family key | Same, but after the build. |
| A missing arm64 or universal APK | The manifest would point at a file that is not there. |
| An empty or unreadable APK | Nothing to hash, so nothing to publish. |
| A failing test or analyzer issue | The release is not the build that was tested. |
| A `versionCode` not above the highest published one | Android refuses it as a downgrade, so it reaches nobody who already has the app. |
| A manifest that does not parse | Every phone would show "the update file is not understood". |

## 6. After a release

- The app offers it on the next launch (or when someone presses check).
- `releases/latest/download/update.json` is what the app reads, so the URL never
  changes and old builds do not need to be told about a new one.
- If a release must be pulled: delete the release, not the tag alone - the manifest
  URL follows `latest`, so removing the newest release makes the previous one the
  answer again. A phone that already downloaded the bad APK keeps it until it is
  replaced by a newer build; that is the one case where a new release with a higher
  `versionCode` is the only fix.

## 7. What a release must never do

- Never reuse a `versionCode`. The app will not offer it and Android will not
  install it.
- Never publish by pushing a tag from a branch that was not tested: the tag is the
  only thing that produces a build, and it builds whatever the tag points at.
- Never change the signing key without a migration plan. Every installed copy is
  tied to the current certificate; a new key means uninstall and lose the saved
  nights.
