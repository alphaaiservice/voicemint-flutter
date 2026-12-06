/// Talk to a VoiceMint agent by voice from a Flutter app.
///
/// See the README: mint a `vm_lst_` token on your backend, ask for the
/// microphone with [VoiceMint.requestMicrophonePermission], then
/// `VoiceMintSession(token: …, wsUrl: …).start()`.
library;

import 'src/method_channel.dart';
import 'src/session.dart';

export 'src/method_channel.dart' show MethodChannelVoiceMint;
export 'src/protocol.dart';
export 'src/session.dart';

const String voiceMintVersion = '0.1.1';

/// Plugin entry points.
class VoiceMint {
  VoiceMint._();

  static final MethodChannelVoiceMint _channel = MethodChannelVoiceMint();

  /// Registered by Flutter (`dartPluginClass`): sessions use the MethodChannel platform.
  static void registerWith() {
    VoiceMintSession.defaultPlatform = () => _channel;
  }

  /// Android: the RECORD_AUDIO prompt. iOS: the microphone prompt (add
  /// `NSMicrophoneUsageDescription` to Info.plist). True when granted.
  static Future<bool> requestMicrophonePermission() => _channel.requestMicrophone();
}
