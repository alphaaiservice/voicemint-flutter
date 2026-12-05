/// The vocabulary of the mobile protocol (protocol/MOBILE-PROTOCOL.md) as the
/// Dart layer sees it. The protocol itself runs in the native SDKs
/// (voicemint-android, voicemint-ios); these are the values they report.
///
/// Pure Dart (no Flutter import): tested with `dart test` as well as `flutter test`.
library;

/// The mobile protocol version this package expects (protocol/test-vectors/manifest.json).
const int protocolVersion = 1;

const String defaultBaseUrl = 'https://voicemint-api.alphaaiservice.com';

enum SessionState {
  connecting('connecting'),
  listening('listening'),
  speaking('speaking'),
  ended('ended'),
  error('error');

  const SessionState(this.wire);
  final String wire;

  static SessionState? fromWire(Object? v) => _find(values, v, (e) => e.wire);
}

enum Speaker {
  user('user'),
  agent('agent');

  const Speaker(this.wire);
  final String wire;

  static Speaker? fromWire(Object? v) => _find(values, v, (e) => e.wire);
}

enum EndReason {
  user('user'),
  server('server'),
  error('error'),
  audioInterrupted('audio-interrupted');

  const EndReason(this.wire);
  final String wire;

  static EndReason? fromWire(Object? v) => _find(values, v, (e) => e.wire);
}

enum ErrorKind {
  invalidToken('invalid-token'),
  micDenied('mic-denied'),
  audio('audio'),
  unauthenticated('unauthenticated'),
  noCredits('no-credits'),
  forbidden('forbidden'),
  notFound('not-found'),
  busy('busy'),
  connectionLost('connection-lost'),
  connectFailed('connect-failed'),
  server('server');

  const ErrorKind(this.wire);
  final String wire;

  static ErrorKind? fromWire(Object? v) => _find(values, v, (e) => e.wire);
}

T? _find<T>(List<T> values, Object? wire, String Function(T) key) {
  for (final v in values) {
    if (key(v) == wire) return v;
  }
  return null;
}

/// What went wrong; [message] is the server's own explanation when it sent one.
class VoiceMintError implements Exception {
  const VoiceMintError(this.kind, {this.message, this.closeCode});

  final ErrorKind kind;
  final String? message;

  /// The WebSocket close code, when the error came from a close.
  final int? closeCode;

  @override
  bool operator ==(Object other) =>
      other is VoiceMintError && other.kind == kind && other.message == message && other.closeCode == closeCode;

  @override
  int get hashCode => Object.hash(kind, message, closeCode);

  @override
  String toString() => 'VoiceMintError(${kind.wire}${message != null ? ', $message' : ''}'
      '${closeCode != null ? ', close $closeCode' : ''})';
}

/// Everything a session reports, in order.
sealed class VoiceMintEvent {
  const VoiceMintEvent();

  /// One event from the native SDK: the `event` entries of
  /// protocol/test-vectors/scenarios.json. Null for anything unrecognised.
  static VoiceMintEvent? fromMap(Map<Object?, Object?> m) {
    switch (m['event']) {
      case 'state':
        final s = SessionState.fromWire(m['state']);
        return s == null ? null : StateEvent(s);
      case 'transcript':
        final role = Speaker.fromWire(m['role']);
        final text = m['text'];
        if (role == null || text is! String) return null;
        return TranscriptEvent(role, text, m['final'] == true);
      case 'level':
        final l = m['level'];
        return l is num ? AgentAudioLevelEvent(l.toDouble()) : null;
      case 'error':
        final kind = ErrorKind.fromWire(m['kind']);
        if (kind == null) return null;
        final msg = m['message'];
        final code = m['close_code'];
        return ErrorEvent(VoiceMintError(kind, message: msg is String ? msg : null, closeCode: code is num ? code.toInt() : null));
      case 'end':
        final r = EndReason.fromWire(m['reason']);
        return r == null ? null : EndEvent(r);
      default:
        return null;
    }
  }
}

class StateEvent extends VoiceMintEvent {
  const StateEvent(this.state);
  final SessionState state;

  @override
  bool operator ==(Object other) => other is StateEvent && other.state == state;
  @override
  int get hashCode => state.hashCode;
  @override
  String toString() => 'StateEvent(${state.wire})';
}

class TranscriptEvent extends VoiceMintEvent {
  const TranscriptEvent(this.role, this.text, this.isFinal);
  final Speaker role;
  final String text;
  final bool isFinal;

  @override
  bool operator ==(Object other) =>
      other is TranscriptEvent && other.role == role && other.text == text && other.isFinal == isFinal;
  @override
  int get hashCode => Object.hash(role, text, isFinal);
  @override
  String toString() => 'TranscriptEvent(${role.wire}, $text, $isFinal)';
}

/// RMS of the agent audio, 0..1; 0 when the agent stops.
class AgentAudioLevelEvent extends VoiceMintEvent {
  const AgentAudioLevelEvent(this.level);
  final double level;

  @override
  bool operator ==(Object other) => other is AgentAudioLevelEvent && other.level == level;
  @override
  int get hashCode => level.hashCode;
  @override
  String toString() => 'AgentAudioLevelEvent($level)';
}

class ErrorEvent extends VoiceMintEvent {
  const ErrorEvent(this.error);
  final VoiceMintError error;

  @override
  bool operator ==(Object other) => other is ErrorEvent && other.error == error;
  @override
  int get hashCode => error.hashCode;
  @override
  String toString() => 'ErrorEvent($error)';
}

class EndEvent extends VoiceMintEvent {
  const EndEvent(this.reason);
  final EndReason reason;

  @override
  bool operator ==(Object other) => other is EndEvent && other.reason == reason;
  @override
  int get hashCode => reason.hashCode;
  @override
  String toString() => 'EndEvent(${reason.wire})';
}

const _localHosts = {'localhost', '127.0.0.1', '[::1]', '::1', '10.0.2.2'};

/// Rule C2: `https://host[/prefix]` + agent id → the socket URL, or null when refused.
String? liveUrlForAgent(String baseUrl, String agentId) {
  if (agentId.isEmpty || baseUrl.contains(' ')) return null;
  final uri = Uri.tryParse(baseUrl);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
  final String scheme;
  switch (uri.scheme.toLowerCase()) {
    case 'https':
    case 'wss':
      scheme = 'wss';
    case 'http':
    case 'ws':
      if (!_localHosts.contains(uri.host.toLowerCase())) return null;
      scheme = 'ws';
    default:
      return null;
  }
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  final port = uri.hasPort ? ':${uri.port}' : '';
  final path = uri.path.replaceAll(RegExp(r'/+$'), '');
  return '$scheme://$host$port$path/api/v1/agents/${encodeSegment(agentId)}/live';
}

/// A `ws_url` from the mint response is usable when wss:// (or ws:// to a local host).
bool isValidWsUrl(String wsUrl) {
  if (wsUrl.contains(' ')) return false;
  final uri = Uri.tryParse(wsUrl);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return false;
  final scheme = uri.scheme.toLowerCase();
  return scheme == 'wss' || (scheme == 'ws' && _localHosts.contains(uri.host.toLowerCase()));
}

/// Percent-encode everything but RFC 3986 unreserved characters.
String encodeSegment(String segment) {
  final sb = StringBuffer();
  for (final b in Uri.encodeComponent(segment).codeUnits) {
    sb.writeCharCode(b);
  }
  // encodeComponent keeps !'()* — encode them too.
  return sb.toString().replaceAllMapped(
      RegExp(r"[!'()*]"), (m) => '%${m[0]!.codeUnitAt(0).toRadixString(16).toUpperCase()}');
}
