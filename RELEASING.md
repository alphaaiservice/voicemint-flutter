# Releasing voicemint (Flutter)

Releases are cut by pushing a tag. `.github/workflows/release.yml` then checks
the version and the native SDK dependencies, runs CI and
`flutter pub publish --dry-run`, publishes to
[pub.dev](https://pub.dev/packages/voicemint) with automated publishing
(GitHub OIDC, no token) and creates the GitHub Release.

## Release order

The plugin links the native SDKs by version:

| platform | dependency | declared in |
|---|---|---|
| Android | `com.alphaaiservice.voicemint:voicemint-android` (Maven Central) | `android/build.gradle` → `voicemintAndroidVersion` |
| iOS | [voicemint-ios](https://github.com/alphaaiservice/voicemint-ios) git tag `vX.Y.Z`: Swift package product `VoiceMint`, or the `VoiceMint` pod from the tag (CocoaPods, app Podfile `:git`/`:tag`) | `ios/voicemint/Package.swift` → `voicemintIOSVersion` **and** `ios/voicemint.podspec` → `voicemint_ios_version` (must match) |

So for a release that needs new native code:

1. release [voicemint-android](https://github.com/alphaaiservice/voicemint-android)
   and [voicemint-ios](https://github.com/alphaaiservice/voicemint-ios) first;
2. wait until voicemint-android is on Maven Central (repo1.maven.org) and the
   voicemint-ios tag `vX.Y.Z` is pushed (voicemint-ios is not on CocoaPods
   trunk, which has been read-only since 2 December 2026);
3. bump `voicemintAndroidVersion`, `voicemintIOSVersion` and
   `voicemint_ios_version` here (and the `:tag` in the README's CocoaPods
   section), then release this package.

The release fails if either dependency is a local path (`mavenLocal()` without
the `voicemintUseMavenLocal` opt-in, `flatDir`, `files()`, a podspec `:path`
or `:git`, a local or extra package in `Package.swift`) or a version that is
not published yet (no Maven Central artifact, no voicemint-ios tag). A dry run
only warns.

## Cut a release

1. Bump the version in **all three** places (the workflow fails if they differ):
   - `pubspec.yaml` → `version`
   - `ios/voicemint.podspec` → `s.version`
   - `android/build.gradle` → `version`

   While the major version is 0, a breaking change bumps the minor version.
2. Add a `## X.Y.Z` section at the top of `CHANGELOG.md` (pub.dev shows it
   too). It becomes the GitHub Release notes, and the release fails without it.
3. Check locally, then merge to `main` through a pull request:

   ```bash
   .github/scripts/release-verify.sh X.Y.Z   # prints the release notes
   .github/scripts/check-native-deps.sh android/build.gradle ios/voicemint.podspec --require-published
   flutter pub get && flutter analyze lib test && flutter test
   flutter pub publish --dry-run
   ```
4. Tag the merged commit on `main` and push the tag:

   ```bash
   git switch main && git pull
   git tag -a vX.Y.Z -m "voicemint (Flutter) X.Y.Z"
   git push origin vX.Y.Z
   ```
5. Approve the `pub.dev` environment deployment if it has required reviewers.

pub.dev versions cannot be deleted (only retracted within 7 days); fix a bad
release with the next patch version.

### Dry run

Actions → **Release** → Run workflow, leave **dry_run** ticked: every check
plus `flutter pub publish --dry-run`. pub.dev only accepts publishing from a
**tag push**, so a manual run never publishes; to retry a failed publish,
re-run the failed jobs of the original tag-push run.

## One-time setup

### pub.dev

1. **Verified publisher.** Create the publisher `alphaaiservice.com` on
   pub.dev (needs a Google account that can verify the domain in Google Search
   Console), and add the team as members.
2. **First publish (manual).** Automated publishing can only be enabled on a
   package that exists, so publish the first version from a clean checkout of
   the tag with `flutter pub publish`, signed in with an account that is a
   member of the publisher. Then on pub.dev → `voicemint` → Admin →
   **Transfer to publisher** `alphaaiservice.com`.
3. **Automated publishing.** pub.dev → `voicemint` → Admin → Automated
   publishing → **Enable publishing from GitHub Actions**:

   | field | value |
   |---|---|
   | Repository | `alphaaiservice/voicemint-flutter` |
   | Tag pattern | `v{{version}}` |
   | Require GitHub Actions environment | on, `pub.dev` |

   Leave "publishing from workflow_dispatch" off: the workflow only publishes
   on tag pushes.

### GitHub (repository settings)

- **Environments → New environment → `pub.dev`**. Recommended: required
  reviewers, and deployment tags limited to `v*`.
- No secrets are needed.

## Note on the publish job

pub.dev's reusable workflow (`dart-lang/setup-dart/.github/workflows/publish.yml`)
runs plain `dart pub publish`, which cannot resolve a Flutter package. The job
therefore installs Flutter, then runs `dart-lang/setup-dart` (which, with
`id-token: write`, registers the GitHub OIDC token for pub.dev) and publishes
with `flutter pub publish --force`.
