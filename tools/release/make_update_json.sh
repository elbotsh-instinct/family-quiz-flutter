#!/usr/bin/env bash
# Writes the update.json the app reads, from the APKs that were actually built.
#
# Every number in it comes from a file on disk: the version and build from
# pubspec.yaml, the size and hash from the APK itself. Nothing is typed by hand
# and nothing is estimated, because a manifest that disagrees with its APK is a
# phone that downloads 24 MB and then refuses to install it.
#
# It fails, loudly, on the three ways a release goes wrong quietly:
#   - the tag and pubspec.yaml disagree, so the phone is offered a version that
#     is not the one being published;
#   - a required APK is missing, so the manifest points at a file that will not
#     be there;
#   - a file cannot be hashed or is empty.
#
# Usage:
#   make_update_json.sh --pubspec pubspec.yaml --tag v0.2.1 \
#     --apk-dir build/app/outputs/flutter-apk --out update.json \
#     [--notes-file notes.md] [--published-at 2026-12-20T18:04:00Z] \
#     [--repository owner/repo] [--badging-file badging.txt] \
#     [--package com.elbotsh.family_quiz]
set -euo pipefail

PUBSPEC=""
TAG=""
APK_DIR=""
OUT=""
NOTES_FILE=""
PUBLISHED_AT=""
REPOSITORY="${GITHUB_REPOSITORY:-}"
BADGING_FILE=""
PACKAGE_NAME="com.elbotsh.family_quiz"

while [ $# -gt 0 ]; do
  case "$1" in
    --pubspec) PUBSPEC="$2"; shift 2 ;;
    --tag) TAG="$2"; shift 2 ;;
    --apk-dir) APK_DIR="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --notes-file) NOTES_FILE="$2"; shift 2 ;;
    --published-at) PUBLISHED_AT="$2"; shift 2 ;;
    --repository) REPOSITORY="$2"; shift 2 ;;
    --badging-file) BADGING_FILE="$2"; shift 2 ;;
    --package) PACKAGE_NAME="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

fail() { echo "make_update_json: $*" >&2; exit 1; }

[ -n "$PUBSPEC" ] || fail "--pubspec is required"
[ -n "$TAG" ] || fail "--tag is required"
[ -n "$APK_DIR" ] || fail "--apk-dir is required"
[ -n "$OUT" ] || fail "--out is required"
[ -f "$PUBSPEC" ] || fail "no pubspec at $PUBSPEC"
[ -d "$APK_DIR" ] || fail "no APK directory at $APK_DIR"

LINE=$(grep '^version:' "$PUBSPEC" | head -1 | sed 's/version: *//')
[ -n "$LINE" ] || fail "$PUBSPEC has no version line"
VERSION="${LINE%%+*}"
BUILD="${LINE#*+}"
[ "$BUILD" != "$LINE" ] || fail "version in $PUBSPEC has no +build: $LINE"
case "$BUILD" in
  ''|*[!0-9]*) fail "build in $PUBSPEC is not a number: $BUILD" ;;
esac
case "$VERSION" in
  *[!0-9.]*) fail "version in $PUBSPEC is not dotted numbers: $VERSION" ;;
esac

# The tag is the release's name and the version inside the APK is the app's. A
# release where they disagree installs and then reports the wrong version, or is
# never offered at all because the manifest claims a version the phone already
# has.
TAG_VERSION="${TAG#v}"
[ "$TAG_VERSION" = "$VERSION" ] || fail "tag $TAG does not match pubspec version $VERSION"

if [ -n "$REPOSITORY" ]; then
  BASE_URL="https://github.com/${REPOSITORY}/releases/download/${TAG}"
else
  fail "--repository (or GITHUB_REPOSITORY) is required: the manifest needs download URLs"
fi

# The manifest is written from pubspec; the APK is what a phone installs. If the
# two disagree, the release advertises a build that is not the one in the file -
# and nobody finds out until a phone refuses to install it. `aapt2 dump badging`
# is the platform's own answer, so it is the one that is checked.
if [ -n "$BADGING_FILE" ]; then
  [ -f "$BADGING_FILE" ] || fail "no badging file at $BADGING_FILE"
  BADGING=$(head -1 "$BADGING_FILE")
  BADGE_PACKAGE=$(printf '%s' "$BADGING" | sed -n "s/.*package: name='\([^']*\)'.*/\1/p")
  BADGE_CODE=$(printf '%s' "$BADGING" | sed -n "s/.*versionCode='\([^']*\)'.*/\1/p")
  BADGE_NAME=$(printf '%s' "$BADGING" | sed -n "s/.*versionName='\([^']*\)'.*/\1/p")
  [ -n "$BADGE_PACKAGE" ] || fail "could not read the package name from $BADGING_FILE"
  [ "$BADGE_PACKAGE" = "$PACKAGE_NAME" ] || fail "the APK is $BADGE_PACKAGE, not $PACKAGE_NAME"
  [ "$BADGE_CODE" = "$BUILD" ] || fail "the APK is versionCode $BADGE_CODE, pubspec says $BUILD"
  [ "$BADGE_NAME" = "$VERSION" ] || fail "the APK is versionName $BADGE_NAME, pubspec says $VERSION"
fi

# arm64 and the universal build are the two that must exist: the first is what a
# phone downloads, the second is the fallback for anything else. The other ABIs
# are listed only when the build produced them.
REQUIRED=("arm64-v8a:app-arm64-v8a-release.apk" "universal:app-release.apk")
OPTIONAL=("armeabi-v7a:app-armeabi-v7a-release.apk" "x86_64:app-x86_64-release.apk")

for pair in "${REQUIRED[@]}"; do
  file="${pair#*:}"
  [ -s "${APK_DIR}/${file}" ] || fail "required APK is missing or empty: ${APK_DIR}/${file}"
done

if [ -n "$NOTES_FILE" ]; then
  [ -f "$NOTES_FILE" ] || fail "no notes file at $NOTES_FILE"
fi

tmp="${OUT}.tmp"
{
  printf '{\n'
  printf '  "version": "%s",\n' "$VERSION"
  printf '  "build": %s,\n' "$BUILD"
  if [ -n "$PUBLISHED_AT" ]; then
    printf '  "publishedAt": "%s",\n' "$PUBLISHED_AT"
  fi
  if [ -n "$NOTES_FILE" ]; then
    printf '  "notes": %s,\n' "$(python3 -c 'import json,sys;print(json.dumps(open(sys.argv[1]).read().strip()))' "$NOTES_FILE")"
  fi
  printf '  "apks": {\n'
  first=1
  for pair in "${REQUIRED[@]}" "${OPTIONAL[@]}"; do
    abi="${pair%%:*}"
    file="${pair#*:}"
    path="${APK_DIR}/${file}"
    if [ ! -s "$path" ]; then
      continue
    fi
    sha=$(sha256sum "$path" | cut -d' ' -f1)
    bytes=$(stat -c %s "$path")
    [ "${#sha}" -eq 64 ] || fail "could not hash $path"
    [ "$bytes" -gt 0 ] || fail "$path is empty"
    if [ $first -eq 0 ]; then
      printf ',\n'
    fi
    first=0
    printf '    "%s": {"url": "%s/%s", "sha256": "%s", "bytes": %s}' \
      "$abi" "$BASE_URL" "$file" "$sha" "$bytes"
  done
  printf '\n  }\n'
  printf '}\n'
} > "$tmp"

# A manifest that does not parse is worse than no release: the phone shows
# "the update file is not understood" on every launch.
python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$tmp" || fail "wrote a manifest that is not valid JSON"
mv "$tmp" "$OUT"
echo "make_update_json: wrote $OUT for $VERSION+$BUILD"
