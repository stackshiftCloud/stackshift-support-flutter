import 'dart:async';

import 'package:flutter/foundation.dart';

class SupportMediaJoin {
  const SupportMediaJoin({
    required this.provider,
    required this.expiresAt,
    required this.payload,
  });
  final String provider;
  final String expiresAt;
  final Object? payload;
}

Future<Map<String, String>> _noHeaders() async => const {};

class SupportCallMediaApi {
  const SupportCallMediaApi({required this.baseUrl, this.headers = _noHeaders});
  final String baseUrl;
  final Future<Map<String, String>> Function() headers;
}

class SupportCallMediaOptions {
  const SupportCallMediaOptions({
    required this.callId,
    required this.api,
    this.inputDeviceId,
    this.listenOnly = false,
  });
  final String callId;
  final SupportCallMediaApi api;
  final String? inputDeviceId;
  final bool listenOnly;
}

class SupportAudioDevice {
  const SupportAudioDevice({required this.id, required this.label});
  final String id;
  final String label;
}

enum SupportCallConnection { connecting, connected, reconnecting, failed }

enum SupportMicPermission { granted, denied, unavailable }

enum SupportAudioRoute { receiver, speaker, bluetooth, wired }

enum SupportReconnectReason { networkChanged, lost }

enum SupportNetworkKind { wifi, cellular, ethernet, unknown }

sealed class SupportCallMediaEvent {
  const SupportCallMediaEvent();
}

class SupportCallConnectionEvent extends SupportCallMediaEvent {
  const SupportCallConnectionEvent(this.state);
  final SupportCallConnection state;
}

class SupportMicPermissionEvent extends SupportCallMediaEvent {
  const SupportMicPermissionEvent(this.state);
  final SupportMicPermission state;
}

class SupportLevelsEvent extends SupportCallMediaEvent {
  const SupportLevelsEvent(this.levels);
  final Map<String, double> levels;
}

class SupportInputLevelEvent extends SupportCallMediaEvent {
  const SupportInputLevelEvent(this.level);
  final double level;
}

class SupportShareEndedEvent extends SupportCallMediaEvent {
  const SupportShareEndedEvent();
}

class SupportAudioRouteEvent extends SupportCallMediaEvent {
  const SupportAudioRouteEvent(this.current, this.available);
  final SupportAudioRoute current;
  final List<SupportAudioRoute> available;
}

class SupportReconnectingEvent extends SupportCallMediaEvent {
  const SupportReconnectingEvent({
    required this.deadlineAt,
    required this.reason,
    this.network = SupportNetworkKind.unknown,
  });
  final DateTime deadlineAt;
  final SupportReconnectReason reason;
  final SupportNetworkKind network;
}

abstract class SupportCallMediaSession {
  Stream<SupportCallMediaEvent> get events;
  void setMuted(bool muted);
  void setInputDevice(String id);
  List<SupportAudioDevice> inputDevices();
  Future<void> startScreenShare();
  void stopScreenShare();
  Future<void> syncTracks();
  Future<List<SupportAudioRoute>> audioRoutes();
  Future<void> setAudioRoute(SupportAudioRoute route);
  Future<void> leave();
}

abstract class SupportCallMediaEngine {
  Future<SupportCallMediaSession> start(
    SupportMediaJoin join,
    SupportCallMediaOptions options,
  );
}

class SupportCallRequests extends ValueNotifier<String?> {
  SupportCallRequests() : super(null);
  void open(String callId) => value = callId;
  void consume(String callId) {
    if (value == callId) value = null;
  }
}
