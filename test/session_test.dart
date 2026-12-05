// Pure-Dart tests (no Flutter import): run with `flutter test` or `dart test`.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:voicemint/src/protocol.dart';
import 'package:voicemint/src/session.dart';

/// protocol/test-vectors: the copy every VoiceMint mobile SDK repository carries.
dynamic load(String name) => jsonDecode(File('protocol/test-vectors/$name').readAsStringSync());

const wsUrl = 'wss://api.example.com/api/v1/agents/a1/live';

class FakePlatform implements VoiceMintPlatform {
  final calls = <List<Object?>>[];
  final controller = StreamController<Map<Object?, Object?>>.broadcast(sync: true);

  void emit(Map<Object?, Object?> m) => controller.add(m);

  @override
  Future<void> create(String id, String token, String wsUrl, bool speakerphone) async =>
      calls.add(['create', id, token, wsUrl, speakerphone]);
  @override
  Future<void> start(String id) async => calls.add(['start', id]);
  @override
  Future<void> stop(String id) async => calls.add(['stop', id]);
  @override
  Future<void> mute(String id, bool muted) async => calls.add(['mute', id, muted]);
  @override
  Future<bool> sendText(String id, String text) async {
    calls.add(['sendText', id, text]);
    return true;
  }

  @override
  Future<void> release(String id) async => calls.add(['release', id]);
  @override
  Stream<Map<Object?, Object?>> get events => controller.stream;
}

/// What the app sees, in the vectors' own shape.
List<Map<String, Object?>> record(VoiceMintSession s) {
  final seen = <Map<String, Object?>>[];
  s.onState = (st) => seen.add({'event': 'state', 'state': st.wire});
  s.onTranscript = (role, text, isFinal) => seen.add({'event': 'transcript', 'role': role.wire, 'text': text, 'final': isFinal});
  s.onAgentAudioLevel = (l) => seen.add({'event': 'level', 'level': l});
  s.onError = (e) => seen.add({'event': 'error', 'kind': e.kind.wire, 'message': e.message, 'close_code': e.closeCode});
  s.onEnd = (r) => seen.add({'event': 'end', 'reason': r.wire});
  return seen;
}

void main() {
  group('protocol vectors', () {
    test('manifest is protocol 1', () {
      expect(load('manifest.json')['protocol'], protocolVersion);
      expect(protocolVersion, 1);
    });

    test('every error kind of the close-code vectors is known', () {
      for (final c in load('close-codes.json')['cases']) {
        if (c['expect'] != null) expect(ErrorKind.fromWire(c['expect']), isNotNull, reason: '$c');
      }
    });

    test('urls (rule C2)', () {
      final v = load('urls.json');
      for (final c in v['cases']) {
        expect(liveUrlForAgent(c['base_url'], c['agent_id']), c['expect'], reason: '$c');
      }
      for (final c in v['ws_urls']) {
        expect(isValidWsUrl(c['ws_url']), c['valid'], reason: '$c');
      }
    });

    test('every scenario event decodes', () {
      for (final s in load('scenarios.json')['scenarios']) {
        for (final step in s['steps']) {
          for (final e in step['expect']) {
            if (e['event'] == null) continue;
            expect(VoiceMintEvent.fromMap({'message': null, 'close_code': null, ...e}), isNotNull, reason: '$e');
          }
        }
      }
    });
  });

  group('VoiceMintSession bridge', () {
    test('replays every scenario: the app sees exactly the native events', () async {
      final scenarios = load('scenarios.json')['scenarios'] as List;
      expect(scenarios.length, greaterThanOrEqualTo(15));
      for (final s in scenarios) {
        final platform = FakePlatform();
        final session = VoiceMintSession(token: 'vm_lst_TESTTOKEN', wsUrl: wsUrl, platform: platform);
        final seen = record(session);
        final streamed = <VoiceMintEvent>[];
        final done = Completer<void>();
        session.events.listen(streamed.add, onDone: done.complete);
        await session.start();
        final expected = <Map<String, Object?>>[];
        for (final step in s['steps']) {
          for (final e in step['expect']) {
            if (e['event'] == null) continue;
            final full = <String, Object?>{
              if (e['event'] == 'error') ...{'message': null, 'close_code': null},
              ...(e as Map).cast<String, Object?>(),
            };
            // JSON numbers: compare levels and codes as the bridge delivers them.
            if (full['level'] is int) full['level'] = (full['level'] as int).toDouble();
            expected.add(full);
            platform.emit({...full, 'id': session.id});
          }
        }
        expect(seen, expected, reason: s['name']);
        expect(streamed.length, expected.length, reason: s['name']);
        if (expected.any((e) => e['event'] == 'end')) {
          await done.future; // the stream closes at the end
          await Future<void>.delayed(Duration.zero);
          expect(platform.calls.last.first, 'release', reason: s['name']);
          expect(platform.controller.hasListener, isFalse, reason: s['name']);
        }
      }
    });

    test('events for another session are ignored', () async {
      final platform = FakePlatform();
      final a = VoiceMintSession(token: 'vm_lst_a', wsUrl: wsUrl, platform: platform);
      final b = VoiceMintSession(token: 'vm_lst_b', wsUrl: wsUrl, platform: platform);
      final seenA = record(a), seenB = record(b);
      await a.start();
      await b.start();
      platform.emit({'id': a.id, 'event': 'state', 'state': 'connecting'});
      expect(seenA, [
        {'event': 'state', 'state': 'connecting'}
      ]);
      expect(seenB, isEmpty);
    });

    test('calls the native side with the session id', () async {
      final platform = FakePlatform();
      final session = VoiceMintSession(token: 'vm_lst_x', agentId: 'a1', platform: platform);
      await session.start();
      await session.mute(true);
      expect(await session.sendText('hi'), isTrue);
      await session.stop();
      expect(platform.calls, [
        ['create', session.id, 'vm_lst_x', 'wss://voicemint-api.alphaaiservice.com/api/v1/agents/a1/live', true],
        ['start', session.id],
        ['mute', session.id, true],
        ['sendText', session.id, 'hi'],
        ['stop', session.id],
      ]);
    });

    test('stop before start ends locally without touching native', () async {
      final platform = FakePlatform();
      final session = VoiceMintSession(token: 'vm_lst_x', wsUrl: wsUrl, platform: platform);
      final seen = record(session);
      await session.stop();
      expect(seen, [
        {'event': 'state', 'state': 'ended'},
        {'event': 'end', 'reason': 'user'},
      ]);
      expect(platform.calls, isEmpty);
      expect(await session.sendText('late'), isFalse);
    });

    test('refuses an invalid URL at construction', () {
      final p = FakePlatform();
      expect(() => VoiceMintSession(token: 'vm_lst_x', wsUrl: 'ws://example.com/x', platform: p), throwsArgumentError);
      expect(() => VoiceMintSession(token: 'vm_lst_x', agentId: '', platform: p), throwsArgumentError);
      expect(() => VoiceMintSession(token: 'vm_lst_x', agentId: 'a', baseUrl: 'http://example.com', platform: p),
          throwsArgumentError);
    });

    test('unknown native events are dropped', () async {
      final platform = FakePlatform();
      final session = VoiceMintSession(token: 'vm_lst_x', wsUrl: wsUrl, platform: platform);
      final seen = record(session);
      await session.start();
      platform.emit({'id': session.id, 'event': 'state', 'state': 'flying'});
      platform.emit({'id': session.id, 'event': 'whatever'});
      expect(seen, isEmpty);
    });
  });
}
