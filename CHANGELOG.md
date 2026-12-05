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
