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
# - <podspec> (CocoaPods) must declare voicemint_ios_version = 'X.Y.Z' and
#   depend on s.dependency 'VoiceMint', "~> #{voicemint_ios_version}"; :path
#   and :git are refused. The app's Podfile takes VoiceMint from the git tag.
# - <podspec dir>/voicemint/Package.swift (Swift Package Manager) must depend
#   on https://github.com/alphaaiservice/voicemint-ios.git upToNextMinor from
#   the same version, and on nothing local.
# - The versions must be published: voicemint-android on Maven Central and the
#   voicemint-ios git tag vX.Y.Z (CocoaPods trunk is read-only since
#   2 December 2026). An error with --require-published (a real release), a
#   warning otherwise (a dry run).
set -euo pipefail

gradle_file="${1:?usage: check-native-deps.sh <build.gradle> <podspec> [--require-published]}"
podspec="${2:?usage: check-native-deps.sh <build.gradle> <podspec> [--require-published]}"
require_published="${3:-}"
package_swift="$(dirname "$podspec")/voicemint/Package.swift"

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
ios_repo="https://github.com/alphaaiservice/voicemint-ios.git"
semver='^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$'
podspec_code="$(grep -v '^[[:space:]]*#' "$podspec")"
ios_version="$(sed -n "s/^ *voicemint_ios_version *= *'\([^']*\)' *\$/\1/p" <<<"$podspec_code")"
if [[ ! "$ios_version" =~ $semver ]]; then
  error "$podspec: expected \"voicemint_ios_version = 'X.Y.Z'\", found '${ios_version}'"
fi
# shellcheck disable=SC2016 # #{...} is Ruby, matched literally
if ! grep -qF -- "s.dependency 'VoiceMint', \"~> #{voicemint_ios_version}\"" <<<"$podspec_code"; then
  error "$podspec: expected s.dependency 'VoiceMint', \"~> #{voicemint_ios_version}\""
fi
# Local paths and git dependencies (s.source is the plugin's own directory).
if grep -v '^ *s\.source *=' <<<"$podspec_code" | grep -nE ':path|:git|:branch|:commit'; then
  error "$podspec: :path / :git dependencies are not allowed in a release"
fi

# Swift Package Manager: same repository, same version, nothing local.
package_code="$(grep -v '^[[:space:]]*//' "$package_swift")"
spm_version="$(sed -n 's/^ *let voicemintIOSVersion: Version = "\([^"]*\)" *$/\1/p' <<<"$package_code")"
if [[ "$spm_version" != "$ios_version" ]]; then
  error "$package_swift: voicemintIOSVersion is '${spm_version}' but $podspec says '${ios_version}'"
fi
if ! grep -qxE " *let voicemintIOSURL = \"${ios_repo//./\.}\" *" <<<"$package_code"; then
  error "$package_swift: expected 'let voicemintIOSURL = \"$ios_repo\"'"
fi
if ! grep -qF '.package(url: voicemintIOSURL, .upToNextMinor(from: voicemintIOSVersion))' <<<"$package_code"; then
  error "$package_swift: expected .package(url: voicemintIOSURL, .upToNextMinor(from: voicemintIOSVersion))"
fi
if grep -nE '\.package\(' <<<"$package_code" | grep -v 'url: voicemintIOSURL'; then
  error "$package_swift: only the voicemint-ios package dependency is allowed"
fi
if grep -nE 'path:|\.binaryTarget|branch:|revision:' <<<"$package_code"; then
  error "$package_swift: local paths, binary targets and branch/revision pins are not allowed in a release"
fi

if [[ "$errors" -gt 0 ]]; then exit 1; fi
echo "voicemint-android $android_version (Maven Central), voicemint-ios $ios_version (git tag v$ios_version; SwiftPM upToNextMinor, CocoaPods ~> $ios_version)"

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

if ! git ls-remote --exit-code --tags "$ios_repo" "refs/tags/v$ios_version" >/dev/null; then
  missing "voicemint-ios has no tag v$ios_version ($ios_repo). Release voicemint-ios first."
fi

if [[ "$errors" -gt 0 ]]; then exit 1; fi
