package com.stackshift.support.calls.flutter

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.stackshift.support.calls.CallAudioRoute
import com.stackshift.support.calls.CallMedia
import com.stackshift.support.calls.CallsTime
import com.stackshift.support.calls.CallMediaApi
import com.stackshift.support.calls.CallMediaEvent
import com.stackshift.support.calls.CallMediaException
import com.stackshift.support.calls.CallMediaJoin
import com.stackshift.support.calls.CallMediaOptions
import com.stackshift.support.calls.CallMediaSession
import com.stackshift.support.calls.CallMicPermission
import com.stackshift.support.calls.SupportCalls
import com.stackshift.support.calls.SupportCallsTokenAuth
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.net.URI
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject

class StackshiftSupportCallsPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private lateinit var context: Context
    private lateinit var channel: MethodChannel
    private lateinit var events: EventChannel
    private val main = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val sessions = ConcurrentHashMap<String, CallMediaSession>()
    private var sink: EventChannel.EventSink? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "stackshift_support_calls")
        channel.setMethodCallHandler(this)
        events = EventChannel(binding.binaryMessenger, "stackshift_support_calls/events")
        events.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        events.setStreamHandler(null)
        scope.cancel()
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { sink = events }

    override fun onCancel(arguments: Any?) { sink = null }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        scope.launch {
            try {
                result.success(perform(call))
            } catch (error: CallMediaException) {
                result.error(error.code, null, error.status)
            } catch (error: NotImplementedError) {
                result.notImplemented()
            } catch (error: Exception) {
                result.error("request_failed", error.message, null)
            }
        }
    }

    private suspend fun perform(call: MethodCall): Any? {
        when (call.method) {
            "configure" -> {
                val origin = URI(call.argument<String>("apiOrigin") ?: throw CallMediaException("not_configured"))
                val auth = SupportCallsTokenAuth(origin, call.argument<String>("pathPrefix") ?: "/support/native/v1") { force -> token(force) }
                SupportCalls.configure(context, auth, SupportCalls.Options(appId = call.argument("appId"), displayName = call.argument("displayName")))
                SupportCalls.onOpenCall = { id -> channel.invokeMethod("openCall", mapOf("callId" to id)) }
                SupportCalls.onCallEndedBySystem = { id -> channel.invokeMethod("callEndedBySystem", mapOf("callId" to id)) }
                return null
            }
            "setAlertDeviceToken" -> {
                SupportCalls.registerDevice(call.argument<String>("token") ?: throw CallMediaException("invalid_input"))
                return null
            }
            "capabilities" -> return SupportCalls.capabilities(context).let {
                mapOf("system_call_ui" to it.systemCallUi, "voip_push" to it.voipPush, "full_screen" to it.fullScreen)
            }
            "handlePush" -> {
                val data = call.argument<Map<String, Any?>>("data").orEmpty().mapValues { it.value?.toString().orEmpty() }
                return SupportCalls.handlePushData(context, data)
            }
            "join" -> {
                val join = SupportCalls.join(string(call, "callId"), call.argument("deviceLabel"))
                return mapOf(
                    "call" to toMap(join.call),
                    "media" to mapOf("provider" to join.media.provider, "expires_at" to join.media.expiresAt, "payload" to toMap(JSONObject(join.media.payload))),
                )
            }
            "decline" -> {
                SupportCalls.decline(string(call, "callId"))
                return null
            }
            "reportEnded" -> {
                SupportCalls.reportEnded(string(call, "callId"))
                return null
            }
            "start" -> {
                val join = call.argument<Map<String, Any?>>("join") ?: throw CallMediaException("invalid_join")
                val api = call.argument<Map<String, Any?>>("api")
                val options = CallMediaOptions(
                    inputDeviceId = call.argument("inputDeviceId"), callId = call.argument("callId"),
                    api = (api?.get("baseUrl") as? String)?.let { url ->
                        val key = api["headersKey"] as? String
                        if (key == null) CallMediaApi(url) else CallMediaApi(url) { mediaHeaders(key) }
                    },
                    listenOnly = call.argument<Boolean>("listenOnly") ?: false,
                )
                val session = CallMedia.start(CallMediaJoin.fromJson(JSONObject(join)), options)
                val id = UUID.randomUUID().toString()
                sessions[id] = session
                session.onEvent = { event -> send(id, event) }
                if (!session.listenOnly) send(id, CallMediaEvent.MicPermission(CallMicPermission.GRANTED))
                send(id, CallMediaEvent.Connection(session.connection.value))
                send(id, session.audioRouteEvent())
                return mapOf("sessionId" to id, "callId" to session.callId, "participantId" to session.participantId)
            }
        }
        val id = string(call, "sessionId")
        val session = sessions[id] ?: throw CallMediaException("left")
        when (call.method) {
            "setMuted" -> session.setMuted(call.argument<Boolean>("muted") ?: false)
            "setInputDevice" -> withContext(Dispatchers.Default) { session.setInputDevice(string(call, "id")) }
            "inputDevices" -> return session.inputDevices().map { mapOf("id" to it.id, "label" to it.label) }
            "audioRoutes" -> return session.audioRoutes().map { it.wire }
            "setAudioRoute" -> session.setAudioRoute(route(string(call, "route")))
            "syncTracks" -> session.syncTracks()
            "startScreenShare" -> session.startScreenShare()
            "stopScreenShare" -> session.stopScreenShare()
            "leave" -> {
                sessions.remove(id)
                session.leave()
            }
            else -> throw NotImplementedError()
        }
        return null
    }

    private fun send(id: String, event: CallMediaEvent) {
        val (type, value) = when (event) {
            is CallMediaEvent.Connection -> "connection" to event.state.wire
            is CallMediaEvent.MicPermission -> "micPermission" to event.permission.wire
            is CallMediaEvent.Levels -> "levels" to event.levels
            is CallMediaEvent.InputLevel -> "inputLevel" to event.level
            CallMediaEvent.ShareEnded -> "shareEnded" to null
            is CallMediaEvent.AudioRoute -> "audioRoute" to mapOf("current" to event.current.wire, "available" to event.available.map { it.wire })
            is CallMediaEvent.Reconnecting -> "reconnecting" to mapOf(
                "deadline_at" to CallsTime.iso(event.deadlineAt), "reason" to event.reason.wire, "network" to event.network,
            )
        }
        main.post { sink?.success(mapOf("sessionId" to id, "type" to type, "value" to value)) }
    }

    private suspend fun token(force: Boolean): String = withContext(Dispatchers.Main) {
        suspendCancellableCoroutine { continuation ->
            channel.invokeMethod("accessToken", mapOf("forceRefresh" to force), object : MethodChannel.Result {
                override fun success(result: Any?) {
                    val token = result as? String
                    if (token != null) continuation.resume(token) else continuation.resumeWithException(CallMediaException("session_required", 401))
                }
                override fun error(code: String, message: String?, details: Any?) =
                    continuation.resumeWithException(CallMediaException("session_required", 401))
                override fun notImplemented() = continuation.resumeWithException(CallMediaException("not_configured"))
            })
        }
    }

    private suspend fun mediaHeaders(key: String): Map<String, String> = withContext(Dispatchers.Main) {
        suspendCancellableCoroutine { continuation ->
            channel.invokeMethod("mediaHeaders", mapOf("key" to key), object : MethodChannel.Result {
                override fun success(result: Any?) =
                    continuation.resume((result as? Map<*, *>).orEmpty().entries.associate { it.key.toString() to it.value.toString() })
                override fun error(code: String, message: String?, details: Any?) = continuation.resume(emptyMap())
                override fun notImplemented() = continuation.resume(emptyMap())
            })
        }
    }

    private fun route(value: String) = CallAudioRoute.entries.firstOrNull { it.wire == value } ?: throw CallMediaException("unknown_audio_route")

    private fun string(call: MethodCall, key: String) = call.argument<String>(key)?.ifEmpty { null } ?: throw CallMediaException("invalid_input")

    private fun toMap(json: JSONObject): Map<String, Any?> = json.keys().asSequence().associateWith { value(json.opt(it)) }

    private fun value(item: Any?): Any? = when (item) {
        is JSONObject -> toMap(item)
        is JSONArray -> (0 until item.length()).map { value(item.opt(it)) }
        JSONObject.NULL -> null
        else -> item
    }
}
