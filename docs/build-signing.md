# How a release is signed, and why the guard stays

Every APK that reaches a phone is signed with one key: the family release key,
certificate subject `CN=Family Quiz, OU=Elbotsh, O=Elbotsh, L=Fayyum, ST=FYM, C=EG`,
SHA-256 `49963a91bb7c2e3a6304ae31e2ea353b2159ac882aaa1ce4c8e8e8113702ebf8`.

Android identifies an app by that certificate. An update signed by a different
key is refused with "App not installed", and the only way past it is to uninstall
the app and lose everything it holds. That is not a preference, it is the
platform's rule, so the key has to be the same on every build for as long as the
app is installed anywhere.

## Where the key lives

Not in this repository, and it must not be. Anyone holding the private key can
sign an APK that a phone with the app installed will accept as an update, so it
is a credential, not a build file.

It is the `ANDROID_SIGNING_BUNDLE_B64` repository secret: base64 of a gzipped tar
holding `android/key.properties` and `android/app/family-quiz-release.jks`. The
workflow unpacks it into `android/` before the build, which is exactly where
`android/app/build.gradle.kts` looks for it.

## Why there is a guard, and why it is not noise

The 0.1.6 release was built on the runner, which had no keystore. Gradle's
release block falls back to the debug signing config when `key.properties` is
missing, so the APK was debug-signed and every installed phone rejected it. The
build was green. Nothing in the log looked wrong. It cost an evening and a
person who could not update.

Two steps in `.github/workflows/release.yml` exist so that cannot happen quietly
again:

- **Unpack the signing keystore** fails the run when the secret is empty, with a
  message saying what a build without it would produce.
- **Check the signing identity** reads the built APK's signer certificate with
  `apksigner` and fails unless it is the fingerprint above. A debug-signed APK
  cannot reach a release even if the fallback fires again.

If a future change makes either step inconvenient, the answer is to fix the
signing, not to delete the check. The check is the only thing standing between a
green build and a phone that cannot install it.

## Checking a published release

Do not trust the upload. Fetch the files the way a phone does and read them:

    curl -sL https://github.com/elbotsh-instinct/family-quiz-flutter/releases/latest/download/update.json
    # then fetch the APK url the manifest names, and compare:
    #   sha256sum against the manifest's sha256
    #   the byte count against the manifest's bytes
    #   the signer certificate against the fingerprint above
