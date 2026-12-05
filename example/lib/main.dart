import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:voicemint/voicemint.dart';

/// Your backend's endpoint that mints live-session tokens (never VoiceMint's API with a secret key).
const tokenEndpoint = 'https://your-backend.example.com/voicemint-token';
const agentId = 'YOUR_AGENT_ID';

void main() => runApp(const MaterialApp(home: TalkPage()));

class TalkPage extends StatefulWidget {
  const TalkPage({super.key});

  @override
  State<TalkPage> createState() => _TalkPageState();
}

class _TalkPageState extends State<TalkPage> {
  VoiceMintSession? _session;
  SessionState? _state;
  double _level = 0;
  final _lines = <String>[];

  Future<Map<String, dynamic>> _mint() async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse(tokenEndpoint));
      req.headers.contentType = ContentType.json; // + your user's auth
      req.write(jsonEncode({'agent_id': agentId}));
      final res = await req.close();
      if (res.statusCode != 200) throw StateError('token endpoint answered ${res.statusCode}');
      return jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
    } finally {
      client.close();
    }
  }

  Future<void> _talk() async {
    if (!await VoiceMint.requestMicrophonePermission()) {
      setState(() => _lines.add('Microphone permission is needed.'));
      return;
    }
    final minted = await _mint(); // right before start: valid 60 s, one session
    final session = VoiceMintSession(token: minted['token'] as String, wsUrl: minted['ws_url'] as String)
      ..onState = ((s) => setState(() => _state = s))
      ..onTranscript = ((role, text, isFinal) {
        if (isFinal) setState(() => _lines.add('${role.wire}: $text'));
      })
      ..onAgentAudioLevel = ((l) => setState(() => _level = l))
      ..onError = ((e) => setState(() => _lines.add('error: ${e.kind.wire} ${e.message ?? ''}')))
      ..onEnd = ((_) => _session = null);
    _session = session;
    await session.start();
  }

  @override
  void dispose() {
    _session?.stop(); // foreground only: hang up when the page goes away
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = _state == SessionState.connecting || _state == SessionState.listening || _state == SessionState.speaking;
    return Scaffold(
      appBar: AppBar(title: Text('VoiceMint — ${_state?.wire ?? 'idle'}')),
      body: Column(children: [
        LinearProgressIndicator(value: _state == SessionState.speaking ? _level.clamp(0, 1) : 0),
        Expanded(child: ListView(children: [for (final l in _lines) ListTile(title: Text(l))])),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            ElevatedButton(onPressed: live ? () => _session?.stop() : _talk, child: Text(live ? 'Hang up' : 'Talk')),
            const SizedBox(width: 8),
            if (live) OutlinedButton(onPressed: () => _session?.mute(true), child: const Text('Mute')),
          ]),
        ),
      ]),
    );
  }
}
