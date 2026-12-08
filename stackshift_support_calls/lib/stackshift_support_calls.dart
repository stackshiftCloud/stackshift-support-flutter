library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:stackshift_support/stackshift_support.dart' as support;

typedef SupportCallsAccessToken = Future<String> Function(bool forceRefresh);

enum CallConnectionState { connecting, connected, reconnecting, failed }

enum CallMicPermission { granted, denied, unavailable }

enum CallAudioRoute { receiver, speaker, bluetooth, wired }

CallAudioRoute? _route(Object? value) {
  final match = CallAudioRoute.values.where((route) => route.name == value);
  return match.isEmpty ? null : match.first;
}

sealed class CallMediaEvent {
  const CallMediaEvent();

  static CallMediaEvent? fromMap(Map<Object?, Object?> map) {
    final value = map['value'];
    switch (map['type']) {
      case 'connection':
        final state = CallConnectionState.values.where((s) => s.name == value);
        return state.isEmpty ? null : CallConnectionEvent(state.first);
      case 'micPermission':
        final permission = CallMicPermission.values.where((p) => p.name == value);
        return permission.isEmpty ? null : CallMicPermissionEvent(permission.first);
      case 'levels':
        if (value is! Map) return null;
        return CallLevelsEvent({
          for (final entry in value.entries)
            if (entry.value is num) entry.key.toString(): (entry.value as num).toDouble(),
        });
      case 'inputLevel':
        return value is num ? CallInputLevelEvent(value.toDouble()) : null;
      case 'shareEnded':
        return const CallShareEndedEvent();
      case 'audioRoute':
        if (value is! Map) return null;
        final current = _route(value['current']);
        if (current == null) return null;
        final available = value['available'];
        return CallAudioRouteEvent(current, [
          if (available is List)
            for (final item in available)
              if (_route(item) case final route?) route,
        ]);
      case 'reconnecting':
        if (value is! Map) return null;
        final deadline = DateTime.tryParse(value['deadline_at']?.toString() ?? '');
        if (deadline == null) return null;
        return CallReconnectingEvent(deadline, value['reason']?.toString() ?? 'lost', value['network']?.toString() ?? 'unknown');
    }
    return null;
  }
}

class CallConnectionEvent extends CallMediaEvent {
  const CallConnectionEvent(this.state);
  final CallConnectionState state;
  @override
  bool operator ==(Object other) => other is CallConnectionEvent && other.state == state;
  @override
  int get hashCode => state.hashCode;
}

class CallMicPermissionEvent extends CallMediaEvent {
  const CallMicPermissionEvent(this.permission);
  final CallMicPermission permission;
  @override
  bool operator ==(Object other) => other is CallMicPermissionEvent && other.permission == permission;
  @override
  int get hashCode => permission.hashCode;
}

class CallLevelsEvent extends CallMediaEvent {
  const CallLevelsEvent(this.levels);
  final Map<String, double> levels;
}

class CallInputLevelEvent extends CallMediaEvent {
  const CallInputLevelEvent(this.level);
  final double level;
  @override
  bool operator ==(Object other) => other is CallInputLevelEvent && other.level == level;
  @override
  int get hashCode => level.hashCode;
}

class CallShareEndedEvent extends CallMediaEvent {
  const CallShareEndedEvent();
  @override
  bool operator ==(Object other) => other is CallShareEndedEvent;
  @override
  int get hashCode => 0;
}

class CallAudioRouteEvent extends CallMediaEvent {
  const CallAudioRouteEvent(this.current, this.available);
  final CallAudioRoute current;
  final List<CallAudioRoute> available;
}

class CallReconnectingEvent extends CallMediaEvent {
  const CallReconnectingEvent(this.deadlineAt, this.reason, this.network);
  final DateTime deadlineAt;
  final String reason;
  final String network;
}

class CallInputDevice {
  const CallInputDevice(this.id, this.label);
  final String id;
  final String label;
}

class CallMediaOptions {
  const CallMediaOptions({this.inputDeviceId, this.callId, this.apiBaseUrl, this.apiHeaders, this.listenOnly = false});
  final String? inputDeviceId;
  final String? callId;
  final String? apiBaseUrl;
  final Future<Map<String, String>> Function()? apiHeaders;
  final bool listenOnly;
}

class CallMediaJoin {
  const CallMediaJoin({required this.provider, this.expiresAt, required this.payload});

  factory CallMediaJoin.fromJson(Map<String, dynamic> json) {
    final provider = json['provider'];
    final payload = json['payload'];
    if (provider is! String || payload is! Map) {
      throw const FormatException('invalid_join');
    }
    return CallMediaJoin(
      provider: provider,
      expiresAt: json['expires_at'] as String?,
      payload: Map<String, dynamic>.from(payload),
    );
  }

  final String provider;
  final String? expiresAt;
  final Map<String, dynamic> payload;

  Map<String, dynamic> toJson() => {
        'provider': provider,
        if (expiresAt != null) 'expires_at': expiresAt,
        'payload': payload,
      };
}

class SupportCallJoin {
  const SupportCallJoin(this.call, this.media);
  final Map<String, dynamic> call;
  final CallMediaJoin media;
}

class SupportCallCapabilities {
  const SupportCallCapabilities({required this.systemCallUi, required this.voipPush, required this.fullScreen});
  final bool systemCallUi;
  final bool voipPush;
  final bool fullScreen;
}

class SupportCallsOptions {
  const SupportCallsOptions({
    this.appId,
    this.voipPushEnabled = false,
    this.callKitAllowed,
    this.displayName,
    this.pathPrefix = '/support/native/v1',
  });
  final String? appId;
  final bool voipPushEnabled;
  final bool? callKitAllowed;
  final String? displayName;
  final String pathPrefix;
}

class SupportCalls {
  SupportCalls._();

  static const MethodChannel channel = MethodChannel('stackshift_support_calls');
  static const EventChannel eventChannel = EventChannel('stackshift_support_calls/events');
  static SupportCallsAccessToken? _accessToken;
  static void Function(String callId)? onOpenCall;
  static void Function(String callId)? onCallEndedBySystem;
  static Stream<Map<Object?, Object?>>? _events;
  static final Map<String, Future<Map<String, String>> Function()> _headers = {};
  static int _headerKeys = 0;

  static String registerHeaders(Future<Map<String, String>> Function() provider) {
    final key = 'h${++_headerKeys}';
    _headers[key] = provider;
    return key;
  }

  static void releaseHeaders(String? key) => _headers.remove(key);

  static Stream<Map<Object?, Object?>> get rawEvents =>
      _events ??= eventChannel.receiveBroadcastStream().where((e) => e is Map).cast<Map<Object?, Object?>>();

  static Future<void> configure({
    required Uri apiOrigin,
    required SupportCallsAccessToken accessToken,
    SupportCallsOptions options = const SupportCallsOptions(),
  }) async {
    _accessToken = accessToken;
    channel.setMethodCallHandler(handleNativeCall);
    await channel.invokeMethod<void>('configure', {
      'apiOrigin': apiOrigin.toString(),
      'pathPrefix': options.pathPrefix,
      'appId': options.appId,
      'voipPushEnabled': options.voipPushEnabled,
      'callKitAllowed': options.callKitAllowed,
      'displayName': options.displayName,
    });
  }

  static Future<Object?> handleNativeCall(MethodCall call) async {
    final args = call.arguments is Map ? call.arguments as Map : const {};
    switch (call.method) {
      case 'accessToken':
        final provider = _accessToken;
        if (provider == null) throw PlatformException(code: 'not_configured');
        return provider(args['forceRefresh'] == true);
      case 'mediaHeaders':
        final provider = _headers[args['key']];
        if (provider == null) return const <String, String>{};
        return provider();
      case 'openCall':
        final id = args['callId'];
        if (id is String) onOpenCall?.call(id);
        return null;
      case 'callEndedBySystem':
        final id = args['callId'];
        if (id is String) onCallEndedBySystem?.call(id);
        return null;
    }
    throw MissingPluginException(call.method);
  }

  static Future<void> setAlertDeviceToken(String token) =>
      channel.invokeMethod<void>('setAlertDeviceToken', {'token': token});

  static Future<SupportCallCapabilities> capabilities() async {
    final map = await channel.invokeMapMethod<String, Object?>('capabilities') ?? const {};
    return SupportCallCapabilities(
      systemCallUi: map['system_call_ui'] == true,
      voipPush: map['voip_push'] == true,
      fullScreen: map['full_screen'] == true,
    );
  }

  static Future<bool> handlePush(Map<String, dynamic> data) async =>
      await channel.invokeMethod<bool>('handlePush', {'data': data}) ?? false;

  static Future<SupportCallJoin> join(String callId, {String? deviceLabel}) async {
    final map = await channel.invokeMapMethod<String, Object?>('join', {
      'callId': callId,
      'deviceLabel': deviceLabel,
    });
    final call = map?['call'];
    final media = map?['media'];
    if (call is! Map || media is! Map) throw const FormatException('invalid_join');
    return SupportCallJoin(
      _json(call),
      CallMediaJoin.fromJson(_json(media)),
    );
  }

  static Future<void> decline(String callId) => channel.invokeMethod<void>('decline', {'callId': callId});

  static Future<void> reportEnded(String callId) => channel.invokeMethod<void>('reportEnded', {'callId': callId});

  static Map<String, dynamic> _json(Map value) => value.map(
        (key, item) => MapEntry(
          key.toString(),
          item is Map ? _json(item) : (item is List ? item.map((e) => e is Map ? _json(e) : e).toList() : item),
        ),
      );
}

class CallMedia {
  CallMedia._();

  static Future<CallMediaSession> start(CallMediaJoin join, {CallMediaOptions options = const CallMediaOptions()}) async {
    final events = SupportCalls.rawEvents;
    final buffer = <Map<Object?, Object?>>[];
    final early = events.listen((event) {
      buffer.add(event);
      if (buffer.length > 64) buffer.removeAt(0);
    });
    final headers = options.apiHeaders;
    final headersKey = options.apiBaseUrl != null && headers != null ? SupportCalls.registerHeaders(headers) : null;
    var started = false;
    try {
      final map = await SupportCalls.channel.invokeMapMethod<String, Object?>('start', {
        'join': join.toJson(),
        'inputDeviceId': options.inputDeviceId,
        'callId': options.callId,
        if (options.apiBaseUrl != null) 'api': {'baseUrl': options.apiBaseUrl, 'headersKey': headersKey},
        'listenOnly': options.listenOnly,
      });
      final id = map?['sessionId'];
      if (id is! String) throw const FormatException('invalid_session');
      started = true;
      return CallMediaSession._(id, map?['callId'] as String? ?? '', map?['participantId'] as String? ?? '', events, buffer, early, headersKey);
    } finally {
      if (!started) {
        SupportCalls.releaseHeaders(headersKey);
        await early.cancel();
      }
    }
  }
}

class CallMediaSession {
  CallMediaSession._(this.id, this.callId, this.participantId, Stream<Map<Object?, Object?>> raw, List<Map<Object?, Object?>> early,
      StreamSubscription<Map<Object?, Object?>> buffering, this._headersKey)
      : _buffering = buffering,
        events = _sessionEvents(id, raw, early, buffering);

  final String? _headersKey;
  final StreamSubscription<Map<Object?, Object?>> _buffering;

  final String id;
  final String callId;
  final String participantId;
  final Stream<CallMediaEvent> events;

  static Stream<CallMediaEvent> _sessionEvents(
    String id,
    Stream<Map<Object?, Object?>> raw,
    List<Map<Object?, Object?>> early,
    StreamSubscription<Map<Object?, Object?>> buffering,
  ) {
    final controller = StreamController<CallMediaEvent>.broadcast();
    StreamSubscription<Map<Object?, Object?>>? subscription;
    void add(Map<Object?, Object?> map) {
      if (map['sessionId'] != id) return;
      final event = CallMediaEvent.fromMap(map);
      if (event != null) controller.add(event);
    }

    controller.onListen = () {
      buffering.cancel();
      for (final map in early) {
        add(map);
      }
      subscription = raw.listen(add);
    };
    controller.onCancel = () => subscription?.cancel();
    return controller.stream;
  }

  Future<void> setMuted(bool muted) => _invoke('setMuted', {'muted': muted});

  Future<void> setInputDevice(String deviceId) => _invoke('setInputDevice', {'id': deviceId});

  Future<List<CallInputDevice>> inputDevices() async {
    final list = await SupportCalls.channel.invokeListMethod<Object?>('inputDevices', {'sessionId': id}) ?? const [];
    return [
      for (final item in list)
        if (item is Map) CallInputDevice(item['id'].toString(), item['label'].toString()),
    ];
  }

  Future<void> syncTracks() => _invoke('syncTracks');

  Future<List<CallAudioRoute>> audioRoutes() async {
    final list = await SupportCalls.channel.invokeListMethod<Object?>('audioRoutes', {'sessionId': id}) ?? const [];
    return [
      for (final item in list)
        if (_route(item) case final route?) route,
    ];
  }

  Future<void> setAudioRoute(CallAudioRoute route) => _invoke('setAudioRoute', {'route': route.name});

  Future<void> startScreenShare() => _invoke('startScreenShare');

  Future<void> stopScreenShare() => _invoke('stopScreenShare');

  Future<void> leave() async {
    try {
      await _invoke('leave');
    } finally {
      SupportCalls.releaseHeaders(_headersKey);
      await _buffering.cancel();
    }
  }

  Future<void> _invoke(String method, [Map<String, Object?> args = const {}]) =>
      SupportCalls.channel.invokeMethod<void>(method, {'sessionId': id, ...args});
}

class StackshiftSupportCalls {
  StackshiftSupportCalls._();

  static support.SupportCallMediaEngine engine() => _SupportCallsEngine();

  static Future<void> configureClient(
    support.StackshiftSupportClient client, {
    SupportCallsOptions options = const SupportCallsOptions(),
  }) async {
    await SupportCalls.configure(
      apiOrigin: client.apiOrigin,
      accessToken: (force) async {
        final current = client.currentSession;
        if (!force && current != null) return current.accessToken;
        return (await client.refresh()).accessToken;
      },
      options: options,
    );
    client.callMedia = engine();
    SupportCalls.onOpenCall = client.openCall;
  }
}

class _SupportCallsEngine implements support.SupportCallMediaEngine {
  @override
  Future<support.SupportCallMediaSession> start(support.SupportMediaJoin join, support.SupportCallMediaOptions options) async {
    final payload = join.payload;
    final values = payload is Map
        ? Map<String, dynamic>.from(payload)
        : payload is String
            ? Map<String, dynamic>.from(jsonDecode(payload) as Map)
            : throw const FormatException('invalid_join');
    try {
      final session = await CallMedia.start(
        CallMediaJoin(provider: join.provider, expiresAt: join.expiresAt, payload: values),
        options: CallMediaOptions(
          inputDeviceId: options.inputDeviceId,
          callId: options.callId,
          apiBaseUrl: options.api.baseUrl,
          apiHeaders: options.api.headers,
          listenOnly: options.listenOnly,
        ),
      );
      return SupportCallsMediaSessionAdapter(session, await session.inputDevices());
    } on PlatformException catch (error) {
      if (error.code == 'mic_denied') return SupportCallsMediaSessionAdapter.blocked(support.SupportMicPermission.denied);
      if (error.code == 'mic_unavailable') {
        return SupportCallsMediaSessionAdapter.blocked(support.SupportMicPermission.unavailable);
      }
      rethrow;
    }
  }
}

class SupportCallsMediaSessionAdapter implements support.SupportCallMediaSession {
  SupportCallsMediaSessionAdapter(CallMediaSession this._session, List<CallInputDevice> devices)
      : _devices = devices,
        events = _session.events.map(map);

  SupportCallsMediaSessionAdapter.blocked(support.SupportMicPermission permission)
      : _session = null,
        _devices = const [],
        events = Stream.value(support.SupportMicPermissionEvent(permission));

  final CallMediaSession? _session;
  List<CallInputDevice> _devices;

  @override
  final Stream<support.SupportCallMediaEvent> events;

  static support.SupportCallMediaEvent map(CallMediaEvent event) => switch (event) {
        CallConnectionEvent(:final state) => support.SupportCallConnectionEvent(support.SupportCallConnection.values.byName(state.name)),
        CallMicPermissionEvent(:final permission) =>
          support.SupportMicPermissionEvent(support.SupportMicPermission.values.byName(permission.name)),
        CallLevelsEvent(:final levels) => support.SupportLevelsEvent(levels),
        CallInputLevelEvent(:final level) => support.SupportInputLevelEvent(level),
        CallShareEndedEvent() => const support.SupportShareEndedEvent(),
        CallAudioRouteEvent(:final current, :final available) => support.SupportAudioRouteEvent(
            supportRoute(current),
            [for (final route in available) supportRoute(route)],
          ),
        CallReconnectingEvent(:final deadlineAt, :final reason, :final network) => support.SupportReconnectingEvent(
            deadlineAt: deadlineAt,
            reason: reason == 'network_changed' ? support.SupportReconnectReason.networkChanged : support.SupportReconnectReason.lost,
            network: support.SupportNetworkKind.values.firstWhere(
              (kind) => kind.name == network,
              orElse: () => support.SupportNetworkKind.unknown,
            ),
          ),
      };

  static support.SupportAudioRoute supportRoute(CallAudioRoute route) => support.SupportAudioRoute.values.byName(route.name);

  @override
  void setMuted(bool muted) => _session?.setMuted(muted);

  @override
  void setInputDevice(String id) {
    final session = _session;
    if (session == null) return;
    session.setInputDevice(id).then((_) => session.inputDevices()).then((devices) => _devices = devices, onError: (_) {});
  }

  @override
  List<support.SupportAudioDevice> inputDevices() =>
      [for (final device in _devices) support.SupportAudioDevice(id: device.id, label: device.label)];

  @override
  Future<List<support.SupportAudioRoute>> audioRoutes() async {
    final session = _session;
    if (session == null) return const [];
    return [for (final route in await session.audioRoutes()) supportRoute(route)];
  }

  @override
  Future<void> setAudioRoute(support.SupportAudioRoute route) async {
    final session = _session;
    if (session == null) throw PlatformException(code: 'left');
    await session.setAudioRoute(CallAudioRoute.values.byName(route.name));
  }

  @override
  Future<void> startScreenShare() async {
    final session = _session;
    if (session == null) throw PlatformException(code: 'left');
    await session.startScreenShare();
  }

  @override
  void stopScreenShare() => _session?.stopScreenShare();

  @override
  Future<void> syncTracks() async => _session?.syncTracks();

  @override
  Future<void> leave() async => _session?.leave();
}
