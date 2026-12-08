import Flutter
import StackshiftSupportCalls
import UIKit

public final class StackshiftSupportCallsPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private let channel: FlutterMethodChannel
  private var sink: FlutterEventSink?
  private var sessions: [String: CallMediaSession] = [:]

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "stackshift_support_calls", binaryMessenger: registrar.messenger())
    let instance = StackshiftSupportCallsPlugin(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
    FlutterEventChannel(name: "stackshift_support_calls/events", binaryMessenger: registrar.messenger())
      .setStreamHandler(instance)
  }

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    Task { @MainActor in
      do {
        result(try await self.perform(call.method, args))
      } catch let error as CallMediaError {
        result(FlutterError(code: error.code, message: nil, details: nil))
      } catch {
        result(FlutterError(code: "request_failed", message: error.localizedDescription, details: nil))
      }
    }
  }

  @MainActor
  private func perform(_ method: String, _ args: [String: Any]) async throws -> Any? {
    let calls = SupportCalls.shared
    switch method {
    case "configure":
      guard let text = args["apiOrigin"] as? String, let origin = URL(string: text) else {
        throw CallMediaError.notConfigured
      }
      let channel = channel
      let auth = SupportCallsTokenAuth(
        apiOrigin: origin, pathPrefix: args["pathPrefix"] as? String ?? "/support/native/v1"
      ) { force in try await Self.token(channel, force) }
      calls.configure(
        auth: auth,
        options: SupportCallsOptions(
          appID: args["appId"] as? String ?? Bundle.main.bundleIdentifier ?? "",
          voipPushEnabled: args["voipPushEnabled"] as? Bool ?? false,
          callKitAllowed: args["callKitAllowed"] as? Bool,
          displayName: args["displayName"] as? String))
      calls.onOpenCall = { [weak self] id in self?.channel.invokeMethod("openCall", arguments: ["callId": id]) }
      calls.onCallEndedBySystem = { [weak self] id in
        self?.channel.invokeMethod("callEndedBySystem", arguments: ["callId": id])
      }
      return nil
    case "setAlertDeviceToken":
      guard let token = args["token"] as? String else { throw CallMediaError.invalidJoin }
      calls.setAlertDeviceToken(hex: token)
      return nil
    case "capabilities":
      return calls.capabilities.body
    case "handlePush":
      return calls.handleNotification(args["data"] as? [AnyHashable: Any] ?? [:])
    case "join":
      let join = try await calls.join(
        callID: try Self.string(args, "callId"), deviceLabel: args["deviceLabel"] as? String)
      let media = (try? JSONSerialization.jsonObject(with: join.media.payload)) ?? [:]
      return [
        "call": (try? JSONSerialization.jsonObject(with: join.call)) ?? [:],
        "media": ["provider": join.media.provider, "expires_at": join.media.expiresAt as Any, "payload": media],
      ]
    case "decline":
      try await calls.decline(callID: try Self.string(args, "callId"))
      return nil
    case "reportEnded":
      calls.reportEnded(callID: try Self.string(args, "callId"))
      return nil
    case "start":
      guard let join = args["join"] as? [String: Any] else { throw CallMediaError.invalidJoin }
      let session = try await CallMedia.start(
        join: try CallMediaJoin(dictionary: join),
        options: mediaOptions(args))
      let id = UUID().uuidString
      sessions[id] = session
      session.onEvent = { [weak self] event in self?.send(id, event) }
      if !session.listenOnly { send(id, .micPermission(.granted)) }
      send(id, .connection(session.connectionState))
      send(id, session.audioRouteEvent())
      return ["sessionId": id, "callId": session.callID, "participantId": session.participantID]
    default:
      break
    }
    let id = try Self.string(args, "sessionId")
    guard let session = sessions[id] else { throw CallMediaError.left }
    switch method {
    case "setMuted": session.setMuted(args["muted"] as? Bool ?? false)
    case "setInputDevice": try session.setInputDevice(try Self.string(args, "id"))
    case "inputDevices": return session.inputDevices().map { ["id": $0.id, "label": $0.label] }
    case "audioRoutes": return session.audioRoutes().map(\.rawValue)
    case "setAudioRoute":
      guard let route = CallAudioRoute(rawValue: try Self.string(args, "route")) else { throw CallMediaError.unknownInputDevice }
      try session.setAudioRoute(route)
    case "syncTracks": await session.syncTracks()
    case "startScreenShare": try await session.startScreenShare()
    case "stopScreenShare": await session.stopScreenShare()
    case "leave":
      sessions.removeValue(forKey: id)
      await session.leave()
    default: throw CallMediaError.http(0, "not_implemented")
    }
    return nil
  }

  private func send(_ id: String, _ event: CallMediaEvent) {
    var value: Any = NSNull()
    let type: String
    switch event {
    case .connection(let state):
      type = "connection"
      value = state.rawValue
    case .micPermission(let permission):
      type = "micPermission"
      value = permission.rawValue
    case .levels(let levels):
      type = "levels"
      value = levels
    case .inputLevel(let level):
      type = "inputLevel"
      value = level
    case .shareEnded:
      type = "shareEnded"
    case .audioRoute(let current, let available):
      type = "audioRoute"
      value = ["current": current.rawValue, "available": available.map(\.rawValue)]
    case .reconnecting(let deadline, let reason, let network):
      type = "reconnecting"
      value = [
        "deadline_at": ISO8601DateFormatter().string(from: deadline), "reason": reason.rawValue, "network": network,
      ]
    }
    sink?(["sessionId": id, "type": type, "value": value])
  }

  private func mediaOptions(_ args: [String: Any]) -> CallMediaOptions {
    let api = args["api"] as? [String: Any]
    let key = api?["headersKey"] as? String
    let channel = channel
    return CallMediaOptions(
      inputDeviceID: args["inputDeviceId"] as? String, callID: args["callId"] as? String,
      api: (api?["baseUrl"] as? String).flatMap(URL.init(string:)).map { url in
        guard let key else { return CallMediaAPI(baseURL: url) }
        return CallMediaAPI(baseURL: url) { await Self.mediaHeaders(channel, key) }
      },
      listenOnly: args["listenOnly"] as? Bool ?? false)
  }

  @MainActor
  private static func mediaHeaders(_ channel: FlutterMethodChannel, _ key: String) async -> [String: String] {
    await withCheckedContinuation { continuation in
      channel.invokeMethod("mediaHeaders", arguments: ["key": key]) { value in
        continuation.resume(returning: value as? [String: String] ?? [:])
      }
    }
  }

  private static func string(_ args: [String: Any], _ key: String) throws -> String {
    guard let value = args[key] as? String, !value.isEmpty else { throw CallMediaError.invalidJoin }
    return value
  }

  @MainActor
  private static func token(_ channel: FlutterMethodChannel, _ force: Bool) async throws -> String {
    try await withCheckedThrowingContinuation { continuation in
      channel.invokeMethod("accessToken", arguments: ["forceRefresh": force]) { value in
        if let token = value as? String {
          continuation.resume(returning: token)
        } else {
          continuation.resume(throwing: CallMediaError.http(401, "session_required"))
        }
      }
    }
  }
}
