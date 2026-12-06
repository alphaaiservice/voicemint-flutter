# VoiceMint for Flutter

Let your Flutter app talk to a [VoiceMint](https://voicemint.alphaaiservice.com)
agent by voice: microphone in, the agent's voice out, live transcripts, barge-in.

> **Never put a VoiceMint secret key (`vm_sk_…`) in an app.** Your backend
> mints a single-use live-session token (`vm_lst_…`, valid 60 s) and gives it
> to the app. The SDK refuses anything else. See [SECURITY.md](SECURITY.md).

## Design: a platform channel to the native SDKs

The plugin wraps the native VoiceMint SDKs
([voicemint-android](https://github.com/alphaaiservice/voicemint-android),
[voicemint-ios](https://github.com/alphaaiservice/voicemint-ios)) over a
MethodChannel + EventChannel, instead of a pure-Dart WebSocket with
`record`/`flutter_sound`-style plugins, because:

- **Echo cancellation needs capture and playback in one native audio path**
  (Android `VOICE_COMMUNICATION` + `AcousticEchoCanceler` with an
  `USAGE_VOICE_COMMUNICATION` track; iOS voice processing with the agent
  playing on the same `AVAudioEngine`). Two independent Dart audio plugins
  cannot guarantee that; streaming 24 kHz PCM through Dart also adds latency
  and jank on the UI isolate.
- **One implementation per platform**: barge-in, audio focus / phone-call
  interruptions and the protocol state machine are written and tested once,
  in Kotlin and Swift, and shared with the React Native SDK.
- The Dart layer stays small and pure (no `dart:io`), so it is tested with
  plain `dart test` against the shared [protocol test vectors](protocol/test-vectors/README.md).

Same API as every VoiceMint mobile SDK ([mobile protocol 1](protocol/MOBILE-PROTOCOL.md)).

## Install

```yaml
dependencies:
  voicemint: ^0.1.0
```

### Publishing order (until 0.1.0 is on the registries)

This plugin depends on the native SDKs as published artifacts:

- **Android** — `com.alphaaiservice.voicemint:voicemint-android:0.1.0` (Maven
  Central). Meanwhile: clone voicemint-android and run
  `./gradlew publishToMavenLocal`, then add `voicemintUseMavenLocal=true` to your
  app's `android/gradle.properties` so the plugin also looks in `mavenLocal()`.
- **iOS** — CocoaPods `VoiceMint` + `VoiceMintCore` 0.1.0 (trunk). Meanwhile, in
  your app's `ios/Podfile`:

  ```ruby
  pod 'VoiceMintCore', :git => 'https://github.com/alphaaiservice/voicemint-ios.git', :tag => 'v0.1.0'
  pod 'VoiceMint',     :git => 'https://github.com/alphaaiservice/voicemint-ios.git', :tag => 'v0.1.0'
  ```
- **pub.dev** — `voicemint`; meanwhile
  `voicemint: {git: {url: https://github.com/alphaaiservice/voicemint-flutter, ref: v0.1.0}}`.

Requirements: Flutter ≥ 3.19, Android minSdk 24, iOS 15.

## Permissions

- **Android**: `RECORD_AUDIO`, `INTERNET` and `MODIFY_AUDIO_SETTINGS` are merged
  from voicemint-android's manifest.
- **iOS** (`ios/Runner/Info.plist`):

  ```xml
  <key>NSMicrophoneUsageDescription</key>
  <string>Talk to our assistant by voice.</string>
  ```

Ask with `await VoiceMint.requestMicrophonePermission()`. `start()` never
prompts: without the permission the session ends with `ErrorKind.micDenied`.

## 1. Mint a token on your backend

```ts
// Node (@voicemint/sdk)
app.post("/voicemint-token", requireUser, async (req, res) => {
  const s = await voicemint.liveSessions.create(req.body.agent_id, {
    variables: { name: req.user.firstName },   // optional: fills {name} in the agent's prompt
  });
  res.json({ ws_url: s.ws_url, token: s.token });
});
```

```python
# Python (voicemint)
@app.post("/voicemint-token")
def voicemint_token(body: dict, user=Depends(current_user)):
    s = client.live_sessions.create(body["agent_id"], variables={"name": user.first_name})
    return {"ws_url": s["ws_url"], "token": s["token"]}
```

Or plain HTTP: `POST https://voicemint-api.alphaaiservice.com/api/v1/agents/{agent_id}/live-sessions`
with `Authorization: Bearer $VOICEMINT_API_KEY` (a key with `agents.write`).
Authenticate *your* user on that endpoint: each token spends your credits.

## 2. Talk

```dart
import 'package:voicemint/voicemint.dart';

if (!await VoiceMint.requestMicrophonePermission()) return;
final minted = await myApi.voicemintToken(agentId);       // right before start: 60 s, one session

final session = VoiceMintSession(token: minted.token, wsUrl: minted.wsUrl);
// or: VoiceMintSession(token: minted.token, agentId: agentId)   // default production URL
session.onState = (s) => setState(() => state = s);        // connecting, listening, speaking, ended, error
session.onTranscript = (role, text, isFinal) { … };          // role: Speaker.user / Speaker.agent
session.onAgentAudioLevel = (level) { … };                   // 0..1
session.onError = (e) { … };                                 // e.kind, e.message, e.closeCode
session.onEnd = (reason) { … };                              // user, server, error, audioInterrupted
await session.start();

await session.mute(true);
await session.sendText('I would like to book a table');
await session.stop();
```

Or listen to `session.events` (a broadcast `Stream<VoiceMintEvent>`:
`StateEvent`, `TranscriptEvent`, `AgentAudioLevelEvent`, `ErrorEvent`,
`EndEvent`; it closes after the end). A complete page: [`example/lib/main.dart`](example/lib/main.dart).

## API

| | |
|---|---|
| `VoiceMintSession({required token, wsUrl})` | the mint response's `ws_url` (must be `wss://`) |
| `VoiceMintSession({required token, agentId, baseUrl, speakerphone})` | socket `wss://…/api/v1/agents/{agentId}/live`; `baseUrl` default `https://voicemint-api.alphaaiservice.com` |
| `start()` | connect and talk; once per session |
| `stop()` | hang up; safe any time, any number of times |
| `mute(bool)` | stop sending the microphone (the session stays open) |
| `sendText(String) → Future<bool>` | typed input while live; false if not sent |
| `onState`, `onTranscript`, `onAgentAudioLevel`, `onError`, `onEnd` / `events` | callbacks / stream |
| `state` | the last state reported |
| `VoiceMint.requestMicrophonePermission()` | the platform prompt |

Error kinds (`ErrorKind`): `invalidToken`, `micDenied`, `audio`,
`unauthenticated` (4401: stale or used token — mint a new one), `noCredits`
(4402), `forbidden` (4403), `notFound` (4404), `busy` (4429 / 1013: retry
shortly), `connectionLost`, `connectFailed`, `server`. No automatic
reconnect; a session is single-use — create a new one with a new token.

## Background

Foreground only (v1): stop the session when the app is paused
(`AppLifecycleState.paused`). An incoming phone call ends it with
`EndReason.audioInterrupted`. Sessions are billed per started minute while
open (under 5 s free, 30-minute cap).

## Tests

```bash
flutter test            # or, without Flutter: dart test (the tests import only pure-Dart files)
```

The tests replay the URL rules and every scenario's events from
`protocol/test-vectors` through the Dart layer with a fake native platform.
The protocol and audio are tested in voicemint-android / voicemint-ios; the
plugin's native code (`android/`, `ios/`) compiles inside a Flutter app and
needs a device to verify audio.

## License

[MIT](LICENSE)
