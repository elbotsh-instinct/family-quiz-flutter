#!/usr/bin/env bash
# Refuses a build whose versionCode is not above every versionCode already
# published.
#
# Android will not install an APK whose versionCode is lower than the copy on the
# phone. It does not say so: the installer shows "App not installed" and nothing
# else, so a downgrade looks exactly like a broken file. That is what happened on
# 17 Dec 2026: the arm64 APK of v0.2.1 shipped as versionCode 25 while the v0.2.0
# already installed on the phone was 2024, and every phone that had the app could
# not take the update while the release page looked fine.
#
# So the floor is discovered, never typed. The highest "build" among the published
# releases' update.json files is the floor. 2024 is added as a hard floor because
# v0.2.0 shipped at that code and its update.json predates the "build" field, so
# the API cannot see it.
#
# It fails closed: if a published update.json cannot be read, the floor is not
# known, and a release that cannot prove it is above the floor does not publish.
#
# Usage:
#   check_version_code_floor.sh --new-code 2025
#   check_version_code_floor.sh --new-code 2025 --tag v0.2.2
#   check_version_code_floor.sh --new-code 2025 --fixtures test/release/fixtures/floor
#
# Options:
#   --new-code N        the versionCode the built APKs carry (required)
#   --tag TAG           the release being built; that release is not part of the
#                       floor, so re-running one tag does not block itself
#   --repository R      owner/repo (default: $GITHUB_REPOSITORY)
#   --api-url U         default: $GITHUB_API_URL or https://api.github.com
#   --hard-floor N      default 2024
#   --fixtures DIR      read the API from DIR instead of the network:
#                       DIR/releases.json plus DIR/<tag>/update.json
#
# The token, when set, is $GITHUB_TOKEN: unauthenticated API calls are capped at
# 60 an hour per address, and a release that fails on a rate limit fails for a
# reason that has nothing to do with the build.
set -euo pipefail

NEW_CODE=""
TAG=""
REPOSITORY="${GITHUB_REPOSITORY:-}"
API_URL="${GITHUB_API_URL:-https://api.github.com}"
HARD_FLOOR=2024
FIXTURES=""

while [ $# -gt 0 ]; do
  case "$1" in
    --new-code) NEW_CODE="$2"; shift 2 ;;
    --tag) TAG="$2"; shift 2 ;;
    --repository) REPOSITORY="$2"; shift 2 ;;
    --api-url) API_URL="$2"; shift 2 ;;
    --hard-floor) HARD_FLOOR="$2"; shift 2 ;;
    --fixtures) FIXTURES="$2"; shift 2 ;;
    *) echo "check_version_code_floor: unknown argument: $1" >&2; exit 2 ;;
  esac
done

# The annotation is the only thing about a failing run that can be read without
# admin rights on the repo, so every failure is one.
fail() {
  printf '::error::%s\n' "$*"
  printf 'check_version_code_floor: %s\n' "$*" >&2
  exit 1
}

note() { printf '::notice::%s\n' "$*"; }

[ -n "$NEW_CODE" ] || fail "--new-code is required: the versionCode the built APKs carry"
case "$NEW_CODE" in
  ''|*[!0-9]*) fail "--new-code must be a whole number, not '$NEW_CODE'" ;;
esac
case "$HARD_FLOOR" in
  ''|*[!0-9]*) fail "--hard-floor must be a whole number, not '$HARD_FLOOR'" ;;
esac

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# --- 1. the published releases, as the API reports them -----------------------
if [ -n "$FIXTURES" ]; then
  [ -f "${FIXTURES}/releases.json" ] || fail "no releases.json in ${FIXTURES}"
  cp "${FIXTURES}/releases.json" "$WORK/releases.json"
else
  [ -n "$REPOSITORY" ] || fail "--repository (or GITHUB_REPOSITORY) is required to find the published releases"
  CURL=(-fsSL --retry 3 --retry-delay 2 -H 'Accept: application/vnd.github+json')
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    CURL+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
  fi
  if ! curl "${CURL[@]}" "${API_URL}/repos/${REPOSITORY}/releases?per_page=100" -o "$WORK/releases.json"; then
    fail "could not read the published releases from ${API_URL}/repos/${REPOSITORY}/releases, so the versionCode floor is unknown. Not publishing a build that cannot be shown to be above it."
  fi
fi

# One line per published release: tag, then the URL of its update.json asset (or
# nothing when it has none). Drafts are not published, so they are not a floor.
if ! python3 - "$WORK/releases.json" "$TAG" > "$WORK/pairs.tsv" <<'PY'
import json
import sys

path, skip_tag = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "")
with open(path, encoding="utf-8") as handle:
    releases = json.load(handle)
if not isinstance(releases, list):
    sys.exit("the releases response is not a list of releases")
for release in releases:
    tag = release.get("tag_name") or ""
    if not tag or release.get("draft"):
        continue
    if skip_tag and tag == skip_tag:
        continue
    url = ""
    for asset in release.get("assets") or []:
        if asset.get("name") == "update.json":
            url = asset.get("browser_download_url") or ""
    print(f"{tag}\t{url}")
PY
then
  fail "could not read the releases response as JSON, so the versionCode floor is unknown. Not publishing a build that cannot be shown to be above it."
fi

# --- 2. the highest build any of them published -------------------------------
HIGHEST=""
HIGHEST_TAG=""
SEEN=""

while IFS=$'\t' read -r rel_tag rel_url; do
  [ -n "$rel_tag" ] || continue
  if [ -z "$rel_url" ]; then
    # v0.1.1 and v0.1.2 predate update.json. They carry no build number at all,
    # and the hard floor covers them.
    SEEN="${SEEN} ${rel_tag}=no-manifest"
    continue
  fi
  manifest="$WORK/${rel_tag}.json"
  if [ -n "$FIXTURES" ]; then
    if [ ! -f "${FIXTURES}/${rel_tag}/update.json" ]; then
      fail "the fixture for ${rel_tag} has no update.json, so the versionCode floor is unknown. Not publishing a build that cannot be shown to be above it."
    fi
    cp "${FIXTURES}/${rel_tag}/update.json" "$manifest"
  elif ! curl -fsSL --retry 3 --retry-delay 2 "$rel_url" -o "$manifest"; then
    fail "could not download ${rel_tag}'s update.json from ${rel_url}, so the versionCode floor is unknown. Not publishing a build that cannot be shown to be above it."
  fi
  build=$(python3 - "$manifest" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    try:
        manifest = json.load(handle)
    except Exception:
        sys.exit("update.json is not JSON")
build = manifest.get("build") if isinstance(manifest, dict) else None
print(build if isinstance(build, int) and not isinstance(build, bool) and build >= 0 else "")
PY
  ) || fail "could not read the build number from ${rel_tag}'s update.json, so the versionCode floor is unknown. Not publishing a build that cannot be shown to be above it."
  if [ -z "$build" ]; then
    # A published manifest with no build number is an old one; the hard floor
    # stands in for it.
    SEEN="${SEEN} ${rel_tag}=no-build"
    continue
  fi
  SEEN="${SEEN} ${rel_tag}=${build}"
  if [ -z "$HIGHEST" ] || [ "$build" -gt "$HIGHEST" ]; then
    HIGHEST="$build"
    HIGHEST_TAG="$rel_tag"
  fi
done < "$WORK/pairs.tsv"

FLOOR="$HARD_FLOOR"
FLOOR_SOURCE="hard floor: v0.2.0 shipped at versionCode 2024 and its update.json predates the build field"
if [ -n "$HIGHEST" ] && [ "$HIGHEST" -gt "$FLOOR" ]; then
  FLOOR="$HIGHEST"
  FLOOR_SOURCE="the highest published build, in ${HIGHEST_TAG}"
fi

# Printed on every run, pass or fail: the numbers are the evidence, and the job
# log needs admin rights while annotations do not.
echo "check_version_code_floor: published:${SEEN:- none}"
echo "check_version_code_floor: floor=${FLOOR} (${FLOOR_SOURCE})"
echo "check_version_code_floor: new=${NEW_CODE}"
note "versionCode floor is ${FLOOR} (${FLOOR_SOURCE}); this build carries ${NEW_CODE}"

# --- 3. the refusal ------------------------------------------------------------
if [ "$NEW_CODE" -le "$FLOOR" ]; then
  fail "versionCode ${NEW_CODE} is not above the highest published versionCode ${FLOOR} (${FLOOR_SOURCE}). Android refuses to install it over the copy on the phone - INSTALL_FAILED_VERSION_DOWNGRADE, the \"App not installed\" dialog - so this release would reach nobody who already has the app. Raise the build number in pubspec.yaml to above ${FLOOR} and tag again."
fi

echo "check_version_code_floor: ok, ${NEW_CODE} > ${FLOOR}"
note "versionCode ${NEW_CODE} is above the floor ${FLOOR}: this build installs over the copy on the phone"
