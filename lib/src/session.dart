/// The session API over an abstract native platform. Pure Dart: the
/// MethodChannel implementation lives in method_channel.dart.
library;

import 'dart:async';

import 'protocol.dart';

/// The native side (method_channel.dart talks to android/ and ios/ in this package).
abstract class VoiceMintPlatform {
  Future<void> create(String id, String token, String wsUrl, bool speakerphone);
  Future<void> start(String id);
  Future<void> stop(String id);
  Future<void> mute(String id, bool muted);
  Future<bool> sendText(String id, String text);
  Future<void> release(String id);

  /// Every native event as a map with `id` + the scenarios.json event fields.
  Stream<Map<Object?, Object?>> get events;
}

int _counter = 0;

/// One voice conversation with a VoiceMint agent; the audio and the protocol run
/// in the native VoiceMint SDKs (echo cancellation, barge-in, interruptions).
///
/// ```dart
/// final session = VoiceMintSession(token: minted.token, wsUrl: minted.wsUrl);
/// session.onState = (s) => setState(() => state = s);
/// await session.start();
/// …
/// await session.stop();
/// ```
class VoiceMintSession {
  /// [token]: a single-use `vm_lst_…` live-session token your backend minted
  /// less than 60 s ago — never a `vm_sk_` secret key. Give [wsUrl] (the mint
  /// response's `ws_url`) or [agentId] (+ [baseUrl], default production).
  /// [speakerphone]: loudspeaker unless a headset is connected (Android).
  VoiceMintSession({
    required this.token,
    String? wsUrl,
    String? agentId,
    String baseUrl = defaultBaseUrl,
    this.speakerphone = true,
    VoiceMintPlatform? platform,
  })  : wsUrl = _resolveUrl(wsUrl, agentId, baseUrl),
        _platform = platform ?? defaultPlatform(),
        id = 'vm-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${(_counter++).toRadixString(36)}';

  /// The platform used when none is passed (set by the Flutter plugin registration).
  static VoiceMintPlatform Function() defaultPlatform =
      () => throw StateError('VoiceMint: no platform. Import package:voicemint/voicemint.dart in a Flutter app.');

  final String id;
  final String token;
  final String wsUrl;
  final bool speakerphone;
  final VoiceMintPlatform _platform;

  void Function(SessionState state)? onState;
  void Function(Speaker role, String text, bool isFinal)? onTranscript;
  void Function(double level)? onAgentAudioLevel;
  void Function(VoiceMintError error)? onError;
  void Function(EndReason reason)? onEnd;

  final _controller = StreamController<VoiceMintEvent>.broadcast(sync: true);
  StreamSubscription<Map<Object?, Object?>>? _subscription;
  Future<void>? _created;
  SessionState? _state;
  bool _ended = false;

  /// Every event, in order (broadcast: listen before [start]); closes after the end.
  Stream<VoiceMintEvent> get events => _controller.stream;

  /// The last state reported; null before [start].
  SessionState? get state => _state;

  /// Connect and start talking. Completes once the native session is starting; follow the events.
  Future<void> start() async {
    _subscribe();
    await _ensureCreated();
    await _platform.start(id);
  }

  /// Hang up; safe any time, any number of times.
  Future<void> stop() async {
    if (_created == null) {
      // Never started: end locally, as the native session would.
      if (!_ended) {
        dispatch(const StateEvent(SessionState.ended));
        dispatch(const EndEvent(EndReason.user));
      }
      return;
    }
    await _created;
    await _platform.stop(id);
  }

  /// Stop sending the microphone; the session stays open.
  Future<void> mute(bool muted) async {
    await _ensureCreated();
    await _platform.mute(id, muted);
  }

  /// Typed input while live; false when not sent (not live yet, or blank).
  Future<bool> sendText(String text) async {
    if (_created == null || _ended) return false;
    await _created;
    return _platform.sendText(id, text);
  }

  /// Deliver one event (used by the platform subscription; public for tests).
  void dispatch(VoiceMintEvent e) {
    if (_ended) return;
    switch (e) {
      case StateEvent(:final state):
        _state = state;
        onState?.call(state);
      case TranscriptEvent(:final role, :final text, :final isFinal):
        onTranscript?.call(role, text, isFinal);
      case AgentAudioLevelEvent(:final level):
        onAgentAudioLevel?.call(level);
      case ErrorEvent(:final error):
        onError?.call(error);
      case EndEvent(:final reason):
        _ended = true;
        onEnd?.call(reason);
    }
    _controller.add(e);
    if (e is EndEvent) _cleanup();
  }

  Future<void> _ensureCreated() => _created ??= _platform.create(id, token, wsUrl, speakerphone);

  void _subscribe() {
    if (_subscription != null || _ended) return;
    _subscription = _platform.events.listen((m) {
      if (m['id'] != id) return;
      final e = VoiceMintEvent.fromMap(m);
      if (e != null) dispatch(e);
    });
  }

  void _cleanup() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(_controller.close());
    if (_created != null) unawaited(_platform.release(id).catchError((_) {}));
  }

  static String _resolveUrl(String? wsUrl, String? agentId, String baseUrl) {
    if (wsUrl != null) {
      if (!isValidWsUrl(wsUrl)) throw ArgumentError.value(wsUrl, 'wsUrl', 'must be wss:// (ws:// only for localhost or 10.0.2.2)');
      return wsUrl;
    }
    final url = liveUrlForAgent(baseUrl, agentId ?? '');
    if (url == null) {
      throw ArgumentError('Give wsUrl, or agentId with an https:// baseUrl (http:// only for localhost or 10.0.2.2).');
    }
    return url;
  }
}
