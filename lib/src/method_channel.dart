import 'package:flutter/services.dart';

import 'session.dart';

/// [VoiceMintPlatform] over a MethodChannel (`voicemint`) and an EventChannel
/// (`voicemint/events`) to the plugin's native code (android/, ios/), which
/// wraps voicemint-android / voicemint-ios.
class MethodChannelVoiceMint implements VoiceMintPlatform {
  MethodChannelVoiceMint({
    MethodChannel methods = const MethodChannel('voicemint'),
    EventChannel events = const EventChannel('voicemint/events'),
  })  : _methods = methods,
        _events = events;

  final MethodChannel _methods;
  final EventChannel _events;
  Stream<Map<Object?, Object?>>? _stream;

  @override
  Future<void> create(String id, String token, String wsUrl, bool speakerphone) => _methods.invokeMethod<void>(
      'create', {'id': id, 'token': token, 'wsUrl': wsUrl, 'speakerphone': speakerphone});

  @override
  Future<void> start(String id) => _methods.invokeMethod<void>('start', {'id': id});

  @override
  Future<void> stop(String id) => _methods.invokeMethod<void>('stop', {'id': id});

  @override
  Future<void> mute(String id, bool muted) => _methods.invokeMethod<void>('mute', {'id': id, 'muted': muted});

  @override
  Future<bool> sendText(String id, String text) async =>
      await _methods.invokeMethod<bool>('sendText', {'id': id, 'text': text}) ?? false;

  @override
  Future<void> release(String id) => _methods.invokeMethod<void>('release', {'id': id});

  @override
  Stream<Map<Object?, Object?>> get events =>
      _stream ??= _events.receiveBroadcastStream().map((e) => (e as Map).cast<Object?, Object?>());

  /// The platform microphone prompt; true when granted.
  Future<bool> requestMicrophone() async => await _methods.invokeMethod<bool>('requestMicrophone') ?? false;
}
