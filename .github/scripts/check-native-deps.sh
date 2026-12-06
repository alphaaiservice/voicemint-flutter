#!/usr/bin/env bash
# Check that this package depends on the native VoiceMint SDKs by explicit,
# released versions, never by local paths. Used by release.yml.
#
#   check-native-deps.sh <android build.gradle> <podspec> [--require-published]
#
# - <android build.gradle> must declare `def voicemintAndroidVersion = "X.Y.Z"`
#   and use it for com.alphaaiservice.voicemint:voicemint-android; mavenLocal()
#   is allowed only behind the voicemintUseMavenLocal opt-in, and flatDir /
#   files() / fileTree() / project() dependencies are refused.
# - <podspec> must depend on the VoiceMint pod by version ("~> X.Y.Z"); :path
#   and :git are refused.
# - The versions must be on Maven Central and CocoaPods trunk: an error with
#   --require-published (a real release), a warning otherwise (a dry run).
set -euo pipefail

gradle_file="${1:?usage: check-native-deps.sh <build.gradle> <podspec> [--require-published]}"
podspec="${2:?usage: check-native-deps.sh <build.gradle> <podspec> [--require-published]}"
require_published="${3:-}"

errors=0
error() {
  echo "::error::$*" >&2
  errors=$((errors + 1))
}

# --- Android -----------------------------------------------------------------
android_version="$(sed -n 's/^ *def voicemintAndroidVersion = "\([^"]*\)".*$/\1/p' "$gradle_file")"
if [[ ! "$android_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
  error "$gradle_file: expected 'def voicemintAndroidVersion = \"X.Y.Z\"', found '${android_version}'"
fi
# shellcheck disable=SC2016 # the ${...} is Groovy, matched literally
if ! grep -qF 'com.alphaaiservice.voicemint:voicemint-android:${voicemintAndroidVersion}' "$gradle_file"; then
  error "$gradle_file: the voicemint-android dependency must use \${voicemintAndroidVersion}"
fi
gradle_code="$(sed 's#//.*$##' "$gradle_file")"
if printf '%s\n' "$gradle_code" | grep -n 'mavenLocal()' | grep -v 'voicemintUseMavenLocal'; then
  error "$gradle_file: mavenLocal() must stay behind the voicemintUseMavenLocal opt-in"
fi
if printf '%s\n' "$gradle_code" | grep -nE 'flatDir|files\(|fileTree\(|project\(' ; then
  error "$gradle_file: local (file/project) dependencies are not allowed in a release"
fi

# --- iOS ---------------------------------------------------------------------
podspec_code="$(grep -v '^[[:space:]]*#' "$podspec")"
ios_version="$(printf '%s\n' "$podspec_code" |
  sed -n "s/^ *s\.dependency *[\"']VoiceMint[\"'] *, *[\"']~> *\([^\"']*\)[\"'].*$/\1/p")"
if [[ ! "$ios_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
  error "$podspec: expected s.dependency 'VoiceMint', '~> X.Y.Z', found '${ios_version}'"
fi
if printf '%s\n' "$podspec_code" | grep -E '^ *s\.dependency' | grep -E ':path|:git'; then
  error "$podspec: :path / :git dependencies are not allowed in a release"
fi

if [[ "$errors" -gt 0 ]]; then exit 1; fi
echo "voicemint-android $android_version (Maven Central), VoiceMint pod ~> $ios_version (CocoaPods trunk)"

# --- Published? --------------------------------------------------------------
missing() {
  if [[ "$require_published" == --require-published ]]; then
    error "$*"
  else
    echo "::warning::$*"
  fi
}

pom="https://repo1.maven.org/maven2/com/alphaaiservice/voicemint/voicemint-android/$android_version/voicemint-android-$android_version.pom"
if ! curl -fs -o /dev/null "$pom"; then
  missing "voicemint-android $android_version is not on Maven Central ($pom). Release voicemint-android first."
fi

for pod in VoiceMint VoiceMintCore; do
  if ! curl -fsS "https://trunk.cocoapods.org/api/v1/pods/$pod" 2>/dev/null |
    jq -e --arg v "$ios_version" 'any(.versions[]; .name == $v)' >/dev/null; then
    missing "$pod $ios_version is not on CocoaPods trunk. Release voicemint-ios first."
  fi
done

if [[ "$errors" -gt 0 ]]; then exit 1; fi
