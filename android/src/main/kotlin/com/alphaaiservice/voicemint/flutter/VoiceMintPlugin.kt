package com.alphaaiservice.voicemint.flutter

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import com.alphaaiservice.voicemint.VoiceMintListener
import com.alphaaiservice.voicemint.VoiceMintSession
import com.alphaaiservice.voicemint.core.EndReason
import com.alphaaiservice.voicemint.core.SessionState
import com.alphaaiservice.voicemint.core.Speaker
import com.alphaaiservice.voicemint.core.VoiceMintError
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.util.concurrent.ConcurrentHashMap

/**
 * The bridge to voicemint-android: MethodChannel `voicemint` (create, start,
 * stop, mute, sendText, release, requestMicrophone) and EventChannel
 * `voicemint/events` (maps shaped like protocol/test-vectors/scenarios.json
 * `event` entries, plus `id`).
 */
class VoiceMintPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler, ActivityAware,
    PluginRegistry.RequestPermissionsResultListener {
    private lateinit var context: Context
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private var sink: EventChannel.EventSink? = null
    private val main = Handler(Looper.getMainLooper())
    private val sessions = ConcurrentHashMap<String, VoiceMintSession>()
    private var activity: ActivityPluginBinding? = null
    private var pendingPermission: MethodChannel.Result? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        methods = MethodChannel(binding.binaryMessenger, "voicemint").also { it.setMethodCallHandler(this) }
        events = EventChannel(binding.binaryMessenger, "voicemint/events").also { it.setStreamHandler(this) }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        sessions.values.forEach { it.stop() }
        sessions.clear()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id")
        when (call.method) {
            "create" -> try {
                val session = VoiceMintSession.fromLiveSession(
                    context,
                    call.argument<String>("token")!!,
                    call.argument<String>("wsUrl")!!,
                    call.argument<Boolean>("speakerphone") ?: true,
                )
                session.listener = listenerFor(id!!)
                sessions[id] = session
                result.success(null)
            } catch (e: IllegalArgumentException) {
                result.error("invalid_config", e.message, null)
            }
            "start" -> withSession(id, result) { it.start() }
            "stop" -> withSession(id, result) { it.stop() }
            "mute" -> withSession(id, result) { it.mute(call.argument<Boolean>("muted") ?: false) }
            "sendText" -> result.success(sessions[id]?.sendText(call.argument<String>("text") ?: "") ?: false)
            "release" -> {
                sessions.remove(id)?.stop()
                result.success(null)
            }
            "requestMicrophone" -> requestMicrophone(result)
            else -> result.notImplemented()
        }
    }

    private inline fun withSession(id: String?, result: MethodChannel.Result, action: (VoiceMintSession) -> Unit) {
        val s = sessions[id] ?: return result.error("unknown_session", "No VoiceMint session $id.", null)
        action(s)
        result.success(null)
    }

    private fun listenerFor(id: String) = object : VoiceMintListener {
        override fun onState(state: SessionState) = emit(id, mapOf("event" to "state", "state" to state.wire))
        override fun onTranscript(role: Speaker, text: String, isFinal: Boolean) =
            emit(id, mapOf("event" to "transcript", "role" to role.wire, "text" to text, "final" to isFinal))
        override fun onAgentAudioLevel(level: Float) = emit(id, mapOf("event" to "level", "level" to level.toDouble()))
        override fun onError(error: VoiceMintError) = emit(
            id,
            mapOf("event" to "error", "kind" to error.kind.wire, "message" to error.message, "close_code" to error.closeCode),
        )
        override fun onEnd(reason: EndReason) = emit(id, mapOf("event" to "end", "reason" to reason.wire))
    }

    /** Listener callbacks already run on the main thread, as EventSink requires. */
    private fun emit(id: String, body: Map<String, Any?>) {
        val payload = HashMap(body)
        payload["id"] = id
        sink?.success(payload)
    }

    // EventChannel
    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    // Permission
    private fun requestMicrophone(result: MethodChannel.Result) {
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            return result.success(true)
        }
        val a: Activity = activity?.activity ?: return result.success(false)
        pendingPermission?.success(false)
        pendingPermission = result
        a.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST_CODE)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        main.post {
            pendingPermission?.success(granted)
            pendingPermission = null
        }
        return true
    }

    // ActivityAware
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        activity?.removeRequestPermissionsResultListener(this)
        activity = null
    }

    private companion object {
        const val REQUEST_CODE = 0x766d // "vm"
    }
}
