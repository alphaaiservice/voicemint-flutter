import AVFoundation
import Flutter
import VoiceMint

/// The bridge to voicemint-ios: MethodChannel `voicemint` and EventChannel
/// `voicemint/events` (maps shaped like protocol/test-vectors/scenarios.json
/// `event` entries, plus `id`).
public final class VoiceMintPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
    private var sessions: [String: VoiceMintSession] = [:]
    private var sink: FlutterEventSink?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = VoiceMintPlugin()
        let methods = FlutterMethodChannel(name: "voicemint", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(instance, channel: methods)
        FlutterEventChannel(name: "voicemint/events", binaryMessenger: registrar.messenger()).setStreamHandler(instance)
    }

    // Method calls arrive on the main thread; session callbacks are delivered on main too.
    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        let id = args["id"] as? String ?? ""
        switch call.method {
        case "create":
            do {
                let session = try VoiceMintSession.fromLiveSession(token: args["token"] as? String ?? "",
                                                                   wsURL: args["wsUrl"] as? String ?? "")
                wire(session, id: id)
                sessions[id] = session
                result(nil)
            } catch {
                result(FlutterError(code: "invalid_config", message: "\(error)", details: nil))
            }
        case "start", "stop", "mute":
            guard let s = sessions[id] else {
                return result(FlutterError(code: "unknown_session", message: "No VoiceMint session \(id).", details: nil))
            }
            if call.method == "start" { s.start() } else if call.method == "stop" { s.stop() } else {
                s.mute(args["muted"] as? Bool ?? false)
            }
            result(nil)
        case "sendText":
            result(sessions[id]?.sendText(args["text"] as? String ?? "") ?? false)
        case "release":
            sessions.removeValue(forKey: id)?.stop()
            result(nil)
        case "requestMicrophone":
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                DispatchQueue.main.async { result(granted) }
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func wire(_ session: VoiceMintSession, id: String) {
        session.onState = { [weak self] in self?.emit(id, ["event": "state", "state": $0.rawValue]) }
        session.onTranscript = { [weak self] role, text, isFinal in
            self?.emit(id, ["event": "transcript", "role": role.rawValue, "text": text, "final": isFinal])
        }
        session.onAgentAudioLevel = { [weak self] in self?.emit(id, ["event": "level", "level": $0]) }
        session.onError = { [weak self] error in
            self?.emit(id, ["event": "error", "kind": error.kind.rawValue,
                            "message": error.message ?? NSNull(), "close_code": error.closeCode ?? NSNull()])
        }
        session.onEnd = { [weak self] in self?.emit(id, ["event": "end", "reason": $0.rawValue]) }
    }

    private func emit(_ id: String, _ body: [String: Any]) {
        var payload = body
        payload["id"] = id
        sink?(payload)
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        sink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        sink = nil
        return nil
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        sessions.values.forEach { $0.stop() }
        sessions.removeAll()
    }
}
