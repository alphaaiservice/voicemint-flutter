## 0.1.1

Released 2026-12-06.

- The default `baseUrl` is now `https://api.voicemint.io`, the VoiceMint
  developer API address. The previous default,
  `https://voicemint-api.alphaaiservice.com`, still works: it serves the same
  API, so apps that pass it explicitly keep working.
- `protocol/` re-synced with the canonical copy: the example host in
  MOBILE-PROTOCOL.md and `test-vectors/urls.json` is now `api.voicemint.io`
  (still protocol 1; no wire change).

## 0.1.0

First release (2026-12-05). Implements mobile protocol 1 through the native
SDKs (voicemint-android 0.1.0, voicemint-ios 0.1.0).

- `VoiceMintSession` (`start`, `stop`, `mute`, `sendText`) with callbacks
  (`onState`, `onTranscript`, `onAgentAudioLevel`, `onError`, `onEnd`) and a
  broadcast `events` stream.
- `VoiceMint.requestMicrophonePermission()`.
- Platform channel (`voicemint`, `voicemint/events`) to Kotlin and Swift plugin
  code wrapping the native SDKs.
- Pure-Dart protocol vocabulary and session layer, tested with the shared
  protocol test vectors.
- Foreground only.
