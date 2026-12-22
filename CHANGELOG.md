## 0.1.2

Released 2026-12-22.

- iOS: uses voicemint-ios 0.1.2 (was 0.1.1), which carries its audio fix.
  `ios/voicemint/Package.swift` now requires "up to the next minor version
  from 0.1.2"; with CocoaPods, take the pods from the tag `v0.1.2` (README
  "iOS" updated).
- README: install from pub.dev (`voicemint: ^0.1.2`); link to voicemint.io.
- `analysis_options.yaml` excludes `build/`, `android/` and `ios/`, as
  Flutter 3.50 adds on `flutter pub get`, so the release tree stays clean.

## 0.1.1

Released 2026-12-06.

- The default `baseUrl` is now `https://api.voicemint.io`, the VoiceMint
  developer API address. The previous default,
  `https://voicemint-api.alphaaiservice.com`, still works: it serves the same
  API, so apps that pass it explicitly keep working.
- `protocol/` re-synced with the canonical copy: the example host in
  MOBILE-PROTOCOL.md and `test-vectors/urls.json` is now `api.voicemint.io`
  (still protocol 1; no wire change).
- iOS: Swift Package Manager support. The plugin's Swift sources moved to
  `ios/voicemint/Sources/voicemint/` with `ios/voicemint/Package.swift`
  (Flutter's plugin layout), which depends on
  `https://github.com/alphaaiservice/voicemint-ios` up to the next minor
  version from 0.1.1 (product `VoiceMint`). The CocoaPods podspec still works
  for apps without Swift Package Manager, but VoiceMint is not on CocoaPods
  trunk (read-only since 2 December 2026), so those apps add it to their
  Podfile from the tag `v0.1.1` (see README "iOS").
- Native SDKs: voicemint-android 0.1.1 (Maven Central) and voicemint-ios
  0.1.1, the first published native releases.
- The release check verifies the voicemint-ios tag instead of CocoaPods trunk.

## 0.1.0

Not published: 0.1.1 is the first version on pub.dev. Kept as history. The
first cut (2026-12-05) implemented mobile protocol 1 through the native SDKs
(voicemint-android 0.1.0, voicemint-ios 0.1.0).

- `VoiceMintSession` (`start`, `stop`, `mute`, `sendText`) with callbacks
  (`onState`, `onTranscript`, `onAgentAudioLevel`, `onError`, `onEnd`) and a
  broadcast `events` stream.
- `VoiceMint.requestMicrophonePermission()`.
- Platform channel (`voicemint`, `voicemint/events`) to Kotlin and Swift plugin
  code wrapping the native SDKs.
- Pure-Dart protocol vocabulary and session layer, tested with the shared
  protocol test vectors.
- Foreground only.
