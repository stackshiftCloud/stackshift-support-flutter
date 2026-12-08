import 'dart:async';
import 'package:flutter/foundation.dart';
import 'call_api.dart';
import 'call_media.dart';
import 'call_models.dart';
import 'client.dart';
import 'event_stream.dart';
import 'models.dart';
import 'realtime.dart';

enum SupportCallPhase {
  start,
  recordingNotice,
  closed,
  signIn,
  rateLimited,
  micBlocked,
  activeElsewhere,
  connecting,
  ai,
  ringingPerson,
  person,
  reconnecting,
  ended,
  dropped,
  callbackOffer,
  callbackBooked,
  failed,
}

class SupportCallController extends ChangeNotifier {
  SupportCallController(this.client);
  final StackshiftSupportClient client;

  SupportCallAvailability? availability;
  String? conversationId;
  SupportCall? call;
  SupportCallback? callback;
  SupportCallbackSlots? slots;
  SupportCallMediaSession? session;
  final segments = <SupportCallSegment>[];
  Map<String, double> levels = const {};
  double inputLevel = 0;
  SupportCallConnection? connection;
  SupportMicPermission? micPermission;
  SupportAudioRoute? audioRoute;
  List<SupportAudioRoute> audioRoutes = const [];
  SupportReconnectingEvent? reconnectDetail;
  bool muted = false, sharing = false, captions = true;
  bool presented = false, busy = false;
  bool? rated;
  int? silenceSeconds, retryAfterSeconds;
  String? elsewhereCallId, inputDeviceId;
  String? summaryStatus;
  List<String>? summaryOverride;
  SupportCallPhase? _screen;
  String? _startKey, _callbackKey;
  StreamSubscription<SupportCallMediaEvent>? _media;
  StreamSubscription<SupportCallLiveEvent>? _live;
  SupportRealtimeSubscription? _realtime;
  Timer? _silenceTimer, _liveRetry;
  bool _disposed = false, _resumed = false;

  bool get callsEnabled =>
      client.callMedia != null && client.branding.value?.callsEnabled == true;
  bool get buttonVisible => callsEnabled && (availability?.visible ?? false);
  bool get live => call?.active == true && session != null;
  bool liveIn(String? id) => live && id != null && call?.conversationId == id;
  bool get minimised => live && !presented;
  List<String> get summary => summaryOverride ?? call?.summary ?? const [];
  String get summaryState => summaryStatus ?? call?.summaryStatus ?? 'none';

  SupportCallPhase get phase {
    final current = call;
    if (_screen == SupportCallPhase.activeElsewhere) return _screen!;
    if (current != null && (current.active || _screen == null)) {
      return _callPhase(current);
    }
    return _screen ?? SupportCallPhase.start;
  }

  SupportCallPhase _callPhase(SupportCall current) {
    if (current.ended) {
      if (current.callbackOffered) return SupportCallPhase.callbackOffer;
      if (current.endedReason == 'dropped') return SupportCallPhase.dropped;
      return SupportCallPhase.ended;
    }
    if (_screen == SupportCallPhase.failed) return SupportCallPhase.failed;
    if (micPermission == SupportMicPermission.denied ||
        micPermission == SupportMicPermission.unavailable) {
      return SupportCallPhase.micBlocked;
    }
    if (current.callbackOffered) return SupportCallPhase.callbackOffer;
    if (current.state == 'reconnecting' ||
        connection == SupportCallConnection.reconnecting) {
      return SupportCallPhase.reconnecting;
    }
    return switch (current.state) {
      'ai' => SupportCallPhase.ai,
      'ringing_person' => SupportCallPhase.ringingPerson,
      'person' => SupportCallPhase.person,
      _ => SupportCallPhase.connecting,
    };
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  Future<void> prepare(String? id) async {
    if (client.callMedia == null || id == null) return;
    try {
      await client.loadBranding();
    } catch (_) {
      return;
    }
    if (!callsEnabled || _disposed) return;
    conversationId = id;
    _listen();
    try {
      final value = await client.callAvailability(id);
      if (_disposed || conversationId != id) return;
      availability = value;
      _emit();
      if (!_resumed) {
        _resumed = true;
        await _resume();
      }
    } catch (_) {}
  }

  Future<void> _resume() async {
    try {
      final active = await client.activeCall();
      if (_disposed) return;
      if (active != null && active.active && session == null) {
        call = active;
        _screen = SupportCallPhase.activeElsewhere;
        elsewhereCallId = active.id;
      }
      callback = await client.activeCallback();
      _emit();
    } catch (_) {}
  }

  void _listen() {
    _realtime ??= client.realtime.subscribe(
      onEvent: _onEvent,
      onPoll: _refetch,
    );
  }

  void _onEvent(SupportEventAction action) {
    if (action.kind == SupportEventKind.resync) return _refetch();
    if (action.kind == SupportEventKind.callback) {
      final value = SupportCallback.fromJson(action.payload);
      if (callback == null || callback!.id == value.id) {
        callback = value.waiting ? value : null;
        if (!value.waiting && _screen == SupportCallPhase.callbackBooked) {
          _screen = null;
        }
        _emit();
      }
      return;
    }
    if (action.kind != SupportEventKind.call) return;
    final id = action.payload['id'] ?? action.payload['call_id'];
    if (call == null || id != call!.id) return;
    switch (action.eventType) {
      case 'call.updated' || 'call.ended':
        _apply(SupportCall.fromJson(action.payload));
      case 'call.moved':
        unawaited(_leave());
        _screen = SupportCallPhase.activeElsewhere;
        elsewhereCallId = call!.id;
        _emit();
      case 'call.summary':
        final value = action.payload['summary'];
        if (value is Map) {
          summaryStatus = value['status'] is String
              ? value['status'] as String
              : null;
          summaryOverride = (value['bullets'] is List
                  ? value['bullets'] as List
                  : const [])
              .whereType<String>()
              .toList();
          _emit();
        }
    }
  }

  void _refetch() {
    final current = call;
    if (current == null || current.ended) return;
    unawaited(
      client.callDetail(current.id).then(_apply, onError: (Object _) {}),
    );
  }

  void _apply(SupportCall value) {
    if (_disposed) return;
    call = value;
    if (value.ended) {
      silenceSeconds = null;
      _silenceTimer?.cancel();
      unawaited(_leave());
    } else {
      unawaited(session?.syncTracks());
    }
    _emit();
  }

  void openStart() {
    final value = availability;
    if (value == null || !value.visible) return;
    presented = true;
    if (live || _screen == SupportCallPhase.activeElsewhere) return _emit();
    _clearEnded();
    _screen = switch (value.state) {
      'closed' => SupportCallPhase.closed,
      'sign_in_required' => SupportCallPhase.signIn,
      'rate_limited' => SupportCallPhase.rateLimited,
      _ => callback?.waiting == true ? SupportCallPhase.callbackBooked : null,
    };
    retryAfterSeconds = value.retryAfterSeconds;
    _emit();
  }

  bool get showStartSheet => presented && _screen == null && call == null;

  Future<void> start({bool recordingAccepted = false}) async {
    final id = conversationId, value = availability;
    if (id == null || value == null || busy) return;
    if (value.recordingEnabled && !recordingAccepted) {
      _screen = SupportCallPhase.recordingNotice;
      presented = true;
      return _emit();
    }
    busy = true;
    presented = true;
    _screen = SupportCallPhase.connecting;
    _emit();
    try {
      _startKey ??= supportIntentKey();
      final created = await client.startCall(
        id,
        idempotencyKey: _startKey!,
        recordingAccepted: value.recordingEnabled ? true : null,
      );
      _startKey = null;
      call = created;
      _screen = null;
      await _attach(() => client.joinCall(created.id));
    } catch (error) {
      _fail(error);
    } finally {
      busy = false;
      _emit();
    }
  }

  Future<SupportCall?> openCall(String id) async {
    try {
      await client.loadBranding();
    } catch (_) {}
    if (!callsEnabled || _disposed) return null;
    _listen();
    try {
      final value = await client.callDetail(id);
      if (_disposed) return null;
      conversationId = value.conversationId;
      call = value;
      presented = true;
      _screen = null;
      _emit();
      return value;
    } catch (error) {
      _fail(error);
      return null;
    }
  }

  Future<void> join(String id) async {
    if (busy) return;
    busy = true;
    _emit();
    try {
      await _attach(() => client.joinCall(id));
    } catch (error) {
      _fail(error);
    } finally {
      busy = false;
      _emit();
    }
  }

  Future<void> moveHere() async {
    final id = elsewhereCallId ?? call?.id;
    if (id == null || busy) return;
    busy = true;
    _emit();
    try {
      await _leave();
      await _attach(() => client.moveCallHere(id));
      _screen = null;
      elsewhereCallId = null;
    } catch (error) {
      _fail(error);
    } finally {
      busy = false;
      _emit();
    }
  }

  Future<void> retry() async {
    final current = call;
    if (current == null || current.ended) return start();
    await _leave();
    micPermission = null;
    _screen = null;
    await join(current.id);
  }

  Future<void> _attach(Future<SupportCallJoin> Function() joining) async {
    final engine = client.callMedia;
    if (engine == null) return;
    final joined = await joining();
    if (_disposed) return;
    call = joined.call;
    presented = true;
    segments.clear();
    summaryOverride = null;
    summaryStatus = null;
    rated = null;
    muted = false;
    sharing = false;
    micPermission = null;
    audioRoute = null;
    audioRoutes = const [];
    reconnectDetail = null;
    connection = SupportCallConnection.connecting;
    _emit();
    final started = await engine.start(
      joined.media,
      client.callMediaOptions(joined.call.id, inputDeviceId: inputDeviceId),
    );
    if (_disposed || call?.id != joined.call.id) {
      await started.leave();
      return;
    }
    session = started;
    _media = started.events.listen(_onMedia);
    _openLive(joined.call.id);
    unawaited(_loadTranscript(joined.call.id));
    if (call?.ended == true) await _leave();
  }

  void _onMedia(SupportCallMediaEvent event) {
    switch (event) {
      case SupportCallConnectionEvent(:final state):
        connection = state;
        if (state == SupportCallConnection.connected) reconnectDetail = null;
        if (state == SupportCallConnection.failed) {
          _screen = SupportCallPhase.failed;
        }
      case SupportMicPermissionEvent(:final state):
        micPermission = state;
      case SupportLevelsEvent(levels: final value):
        levels = value;
      case SupportInputLevelEvent(:final level):
        inputLevel = level;
      case SupportShareEndedEvent():
        sharing = false;
      case SupportAudioRouteEvent(:final current, :final available):
        audioRoute = current;
        audioRoutes = List.unmodifiable(available);
      case SupportReconnectingEvent():
        reconnectDetail = event;
    }
    _emit();
  }

  void _openLive(String id) {
    _live?.cancel();
    _liveRetry?.cancel();
    _live = client
        .callEvents(id)
        .listen(
          (event) {
            switch (event) {
              case SupportCallTranscriptEvent(:final segment):
                _merge(segment);
              case SupportCallSilenceEvent(:final secondsLeft):
                _silence(secondsLeft);
              case SupportCallStreamReconnect():
                break;
            }
            _emit();
          },
          onError: (Object _) => _reopenLive(id),
          onDone: () => _reopenLive(id),
        );
  }

  void _reopenLive(String id) {
    if (_disposed || call?.id != id || call?.ended != false || session == null)
      return;
    _liveRetry?.cancel();
    _liveRetry = Timer(const Duration(seconds: 2), () {
      if (_disposed || call?.id != id || session == null) return;
      unawaited(_loadTranscript(id));
      _openLive(id);
    });
  }

  Future<void> _loadTranscript(String id) async {
    try {
      final items = await client.callTranscript(id);
      if (_disposed || call?.id != id) return;
      for (final item in items) {
        _merge(item);
      }
      _emit();
    } catch (_) {}
  }

  void _merge(SupportCallSegment segment) {
    final index = segments.indexWhere((item) => item.id == segment.id);
    if (index >= 0) {
      segments[index] = segment;
    } else {
      segments.add(segment);
      segments.sort((a, b) => a.startedMs.compareTo(b.startedMs));
    }
  }

  void _silence(int seconds) {
    silenceSeconds = seconds;
    _silenceTimer?.cancel();
    _silenceTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final left = (silenceSeconds ?? 0) - 1;
      silenceSeconds = left > 0 ? left : 0;
      if (left <= 0) timer.cancel();
      _emit();
    });
  }

  Future<void> stillHere() async {
    final id = call?.id;
    if (id == null) return;
    _silenceTimer?.cancel();
    silenceSeconds = null;
    _emit();
    try {
      await client.stillHere(id);
    } catch (error) {
      _fail(error);
    }
  }

  Future<void> handover() => _update((id) => client.handoverCall(id));

  Future<void> end([String reason = 'caller_hangup']) async {
    final current = call;
    if (current == null || current.ended) return dismiss();
    await _update((id) => client.endCall(id, reason));
    await _leave();
    if (reason == 'switched_to_chat') dismiss();
  }

  Future<void> _update(Future<SupportCall> Function(String id) action) async {
    final id = call?.id;
    if (id == null || busy) return;
    busy = true;
    _emit();
    try {
      _apply(await action(id));
    } catch (error) {
      _fail(error);
    } finally {
      busy = false;
      _emit();
    }
  }

  Future<void> decline(String id) async {
    try {
      await client.declineCall(id);
    } catch (_) {}
  }

  Future<void> rate(bool helpful) async {
    final id = call?.id;
    if (id == null || rated != null) return;
    rated = helpful;
    _emit();
    try {
      await client.rateCall(id, helpful);
    } catch (_) {
      rated = null;
      _emit();
    }
  }

  void toggleMute() {
    muted = !muted;
    session?.setMuted(muted);
    _emit();
  }

  Future<void> toggleShare() async {
    final current = session;
    if (current == null) return;
    if (sharing) {
      current.stopScreenShare();
      sharing = false;
    } else {
      try {
        await current.startScreenShare();
        sharing = true;
      } catch (_) {
        sharing = false;
      }
    }
    _emit();
  }

  bool get speakerAvailable => audioRoutes.length > 1;

  Future<void> toggleSpeaker() async {
    final current = session;
    if (current == null || !speakerAvailable) return;
    final SupportAudioRoute? next;
    if (audioRoute == SupportAudioRoute.speaker) {
      next = [
        SupportAudioRoute.wired,
        SupportAudioRoute.bluetooth,
        SupportAudioRoute.receiver,
      ].where(audioRoutes.contains).firstOrNull;
    } else {
      next = audioRoutes.contains(SupportAudioRoute.speaker)
          ? SupportAudioRoute.speaker
          : null;
    }
    if (next == null) return;
    await current.setAudioRoute(next);
    if (session != current) return;
    audioRoute = next;
    _emit();
  }

  void toggleCaptions() {
    captions = !captions;
    _emit();
  }

  List<SupportAudioDevice> get inputDevices =>
      session?.inputDevices() ?? const [];

  void setInputDevice(String id) {
    inputDeviceId = id;
    session?.setInputDevice(id);
    _emit();
  }

  Future<void> showTranscript() async {
    final id = call?.id;
    if (id == null || segments.isNotEmpty) return;
    await _loadTranscript(id);
  }

  void openCallback() {
    presented = true;
    _screen = SupportCallPhase.callbackOffer;
    _emit();
    unawaited(loadSlots());
  }

  Future<void> loadSlots() async {
    if (!(availability?.callbackSlots ?? true)) return;
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    try {
      slots = await client.callbackSlots(
        '${now.year}-${two(now.month)}-${two(now.day)}',
      );
      _emit();
    } catch (_) {}
  }

  Future<void> bookCallback({DateTime? at}) async {
    final id = conversationId ?? call?.conversationId;
    if (id == null || busy) return;
    busy = true;
    _emit();
    try {
      _callbackKey ??= supportIntentKey();
      callback = await client.bookCallback(
        id,
        kind: at == null ? 'asap' : 'slot',
        scheduledFor: at,
        idempotencyKey: _callbackKey!,
      );
      _callbackKey = null;
      call = null;
      _screen = SupportCallPhase.callbackBooked;
    } catch (error) {
      _fail(error);
    } finally {
      busy = false;
      _emit();
    }
  }

  Future<void> cancelCallback() async {
    final current = callback;
    if (current == null || busy) return;
    busy = true;
    _emit();
    try {
      await client.cancelCallback(current.id);
      callback = null;
      if (_screen == SupportCallPhase.callbackBooked) dismiss();
    } catch (error) {
      _fail(error);
    } finally {
      busy = false;
      _emit();
    }
  }

  void minimise() {
    if (live) {
      presented = false;
      _emit();
    } else {
      dismiss();
    }
  }

  void restore() {
    presented = true;
    _emit();
  }

  void dismiss() {
    presented = false;
    if (_screen != SupportCallPhase.activeElsewhere || call == null) {
      _screen = null;
    }
    if (call?.ended == true) _clearEnded();
    _emit();
  }

  void _clearEnded() {
    if (call?.ended != true) return;
    call = null;
    segments.clear();
    summaryOverride = null;
    summaryStatus = null;
    rated = null;
  }

  void _fail(Object error) {
    if (_disposed) return;
    if (error is! SupportRequestException) {
      _screen = SupportCallPhase.failed;
      return _emit();
    }
    switch (error.code) {
      case 'calls_unavailable':
        if (supportErrorReason(error) == 'closed') {
          _screen = SupportCallPhase.closed;
        } else {
          availability = null;
          presented = false;
          _screen = null;
        }
      case 'plan_upgrade_required':
        availability = null;
        presented = false;
        _screen = null;
      case 'sign_in_required':
        _screen = SupportCallPhase.signIn;
      case 'call_rate_limited':
        retryAfterSeconds = supportRetryAfter(error);
        _screen = SupportCallPhase.rateLimited;
      case 'call_active_elsewhere':
        elsewhereCallId = supportErrorCallId(error);
        _screen = SupportCallPhase.activeElsewhere;
      case 'call_not_active':
        _refetch();
      default:
        _screen = SupportCallPhase.failed;
    }
    _emit();
  }

  Future<void> _leave() async {
    final current = session;
    session = null;
    sharing = false;
    audioRoute = null;
    audioRoutes = const [];
    reconnectDetail = null;
    levels = const {};
    inputLevel = 0;
    connection = null;
    await _media?.cancel();
    _media = null;
    await _live?.cancel();
    _live = null;
    _liveRetry?.cancel();
    if (current != null) {
      try {
        await current.leave();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _realtime?.cancel();
    _silenceTimer?.cancel();
    unawaited(_leave());
    super.dispose();
  }
}
