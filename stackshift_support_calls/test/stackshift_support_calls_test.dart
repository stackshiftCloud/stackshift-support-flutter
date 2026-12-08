import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/stackshift_support.dart' as support;
import 'package:stackshift_support_calls/stackshift_support_calls.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  MockStreamHandlerEventSink? sink;

  setUp(() {
    calls.clear();
    messenger.setMockStreamHandler(SupportCalls.eventChannel, MockStreamHandler.inline(onListen: (_, events) => sink = events));
    messenger.setMockMethodCallHandler(SupportCalls.channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'join':
          return {
            'call': {'id': 'c1', 'state': 'connecting'},
            'media': {
              'provider': 'cloudflare',
              'expires_at': '2026-12-06T10:00:00Z',
              'payload': {'call_id': 'c1', 'participant_id': 'p1'},
            },
          };
        case 'capabilities':
          return {'system_call_ui': true, 'voip_push': false, 'full_screen': true};
        case 'start':
          sink?.success({'sessionId': 's1', 'type': 'connection', 'value': 'connecting'});
          sink?.success({
            'sessionId': 's1',
            'type': 'audioRoute',
            'value': {'current': 'receiver', 'available': ['receiver', 'speaker']},
          });
          return {'sessionId': 's1', 'callId': 'c1', 'participantId': 'p1'};
        case 'inputDevices':
          return [
            {'id': '1', 'label': 'Built-in'},
          ];
        case 'audioRoutes':
          return ['receiver', 'speaker', 'car', 'bluetooth'];
      }
      return null;
    });
  });

  test('parses native events', () {
    expect(CallMediaEvent.fromMap({'type': 'connection', 'value': 'reconnecting'}),
        const CallConnectionEvent(CallConnectionState.reconnecting));
    expect(CallMediaEvent.fromMap({'type': 'micPermission', 'value': 'denied'}),
        const CallMicPermissionEvent(CallMicPermission.denied));
    expect(CallMediaEvent.fromMap({'type': 'inputLevel', 'value': 1}), const CallInputLevelEvent(1));
    expect(CallMediaEvent.fromMap({'type': 'shareEnded'}), const CallShareEndedEvent());
    final levels = CallMediaEvent.fromMap({
      'type': 'levels',
      'value': {'p1': 0.5, 'p2': 'x'},
    });
    expect((levels as CallLevelsEvent).levels, {'p1': 0.5});
    expect(CallMediaEvent.fromMap({'type': 'connection', 'value': 'weird'}), isNull);
    expect(CallMediaEvent.fromMap({'type': 'unknown'}), isNull);
    final route = CallMediaEvent.fromMap({
      'type': 'audioRoute',
      'value': {'current': 'speaker', 'available': ['receiver', 'speaker', 'car']},
    }) as CallAudioRouteEvent;
    expect(route.current, CallAudioRoute.speaker);
    expect(route.available, [CallAudioRoute.receiver, CallAudioRoute.speaker]);
    final reconnecting = CallMediaEvent.fromMap({
      'type': 'reconnecting',
      'value': {'deadline_at': '2026-12-06T10:00:20.000Z', 'reason': 'network_changed', 'network': 'cellular'},
    }) as CallReconnectingEvent;
    expect(reconnecting.deadlineAt, DateTime.utc(2026, 12, 6, 10, 0, 20));
    expect(reconnecting.reason, 'network_changed');
    expect(reconnecting.network, 'cellular');
  });

  test('join, capabilities and session calls go through the channel', () async {
    final join = await SupportCalls.join('c1', deviceLabel: 'Phone');
    expect(join.call['state'], 'connecting');
    expect(join.media.provider, 'cloudflare');
    expect(join.media.payload['participant_id'], 'p1');
    expect(calls.last.arguments, {'callId': 'c1', 'deviceLabel': 'Phone'});

    final capabilities = await SupportCalls.capabilities();
    expect(capabilities.systemCallUi, isTrue);
    expect(capabilities.voipPush, isFalse);

    final session = await CallMedia.start(join.media);
    expect(session.id, 's1');
    expect(calls.last.arguments['join'], join.media.toJson());
    await session.setMuted(true);
    expect(calls.last.arguments, {'sessionId': 's1', 'muted': true});
    expect((await session.inputDevices()).single.label, 'Built-in');
    await session.leave();
    expect(calls.last.method, 'leave');
  });

  test('answers native token requests and open hooks', () async {
    await SupportCalls.configure(
      apiOrigin: Uri.parse('https://api.example'),
      accessToken: (force) async => force ? 'fresh' : 'cached',
    );
    expect(calls.last.method, 'configure');
    expect(calls.last.arguments['apiOrigin'], 'https://api.example');
    expect(await SupportCalls.handleNativeCall(const MethodCall('accessToken', {'forceRefresh': true})), 'fresh');
    expect(await SupportCalls.handleNativeCall(const MethodCall('accessToken', {'forceRefresh': false})), 'cached');
    String? opened;
    SupportCalls.onOpenCall = (id) => opened = id;
    await SupportCalls.handleNativeCall(const MethodCall('openCall', {'callId': 'c9'}));
    expect(opened, 'c9');
  });

  test('engine adapts sessions to the support interface', () async {
    var issued = 0;
    Future<Map<String, String>> bearer() async => {'Authorization': 'Bearer t${++issued}'};
    final engine = StackshiftSupportCalls.engine();
    final session = await engine.start(
      const support.SupportMediaJoin(provider: 'cloudflare', expiresAt: '2026-12-06T10:00:00Z', payload: {'participant_id': 'p1'}),
      support.SupportCallMediaOptions(
        callId: 'c1',
        api: support.SupportCallMediaApi(baseUrl: 'https://api.example/support/native/v1', headers: bearer),
      ),
    );
    final start = calls.lastWhere((call) => call.method == 'start').arguments as Map;
    expect(start['callId'], 'c1');
    final api = start['api'] as Map;
    expect(api['baseUrl'], 'https://api.example/support/native/v1');
    final key = api['headersKey'];
    expect(await SupportCalls.handleNativeCall(MethodCall('mediaHeaders', {'key': key})), {'Authorization': 'Bearer t1'});
    expect(await SupportCalls.handleNativeCall(MethodCall('mediaHeaders', {'key': key})), {'Authorization': 'Bearer t2'});
    expect(session.inputDevices().single.label, 'Built-in');
    await session.syncTracks();
    expect(calls.last.method, 'syncTracks');
    await session.leave();
    expect(await SupportCalls.handleNativeCall(MethodCall('mediaHeaders', {'key': key})), isEmpty);
    expect(
      SupportCallsMediaSessionAdapter.map(const CallConnectionEvent(CallConnectionState.connected)),
      isA<support.SupportCallConnectionEvent>().having((e) => e.state, 'state', support.SupportCallConnection.connected),
    );
    final blocked = SupportCallsMediaSessionAdapter.blocked(support.SupportMicPermission.denied);
    final first = await blocked.events.first;
    expect((first as support.SupportMicPermissionEvent).state, support.SupportMicPermission.denied);
  });

  Future<support.SupportCallMediaSession> adapted() => StackshiftSupportCalls.engine().start(
        const support.SupportMediaJoin(provider: 'cloudflare', expiresAt: '2026-12-06T10:00:00Z', payload: {'participant_id': 'p1'}),
        support.SupportCallMediaOptions(
          callId: 'c1',
          api: support.SupportCallMediaApi(baseUrl: 'https://api.example/support/native/v1', headers: () async => const {}),
        ),
      );

  test('adapter forwards audio route and reconnecting events', () {
    final route = SupportCallsMediaSessionAdapter.map(
      const CallAudioRouteEvent(CallAudioRoute.bluetooth, [CallAudioRoute.receiver, CallAudioRoute.speaker, CallAudioRoute.bluetooth]),
    ) as support.SupportAudioRouteEvent;
    expect(route.current, support.SupportAudioRoute.bluetooth);
    expect(route.available, [support.SupportAudioRoute.receiver, support.SupportAudioRoute.speaker, support.SupportAudioRoute.bluetooth]);
    final deadline = DateTime.utc(2026, 12, 6, 10, 0, 20);
    final changed = SupportCallsMediaSessionAdapter.map(CallReconnectingEvent(deadline, 'network_changed', 'cellular'))
        as support.SupportReconnectingEvent;
    expect(changed.deadlineAt, deadline);
    expect(changed.reason, support.SupportReconnectReason.networkChanged);
    expect(changed.network, support.SupportNetworkKind.cellular);
    final lost = SupportCallsMediaSessionAdapter.map(CallReconnectingEvent(deadline, 'lost', 'satellite'))
        as support.SupportReconnectingEvent;
    expect(lost.reason, support.SupportReconnectReason.lost);
    expect(lost.network, support.SupportNetworkKind.unknown);
  });

  test('adapter lists and sets audio routes through the channel', () async {
    final session = await adapted();
    expect(await session.audioRoutes(), [support.SupportAudioRoute.receiver, support.SupportAudioRoute.speaker, support.SupportAudioRoute.bluetooth]);
    await session.setAudioRoute(support.SupportAudioRoute.speaker);
    expect(calls.last.method, 'setAudioRoute');
    expect(calls.last.arguments, {'sessionId': 's1', 'route': 'speaker'});
    await session.leave();
    final blocked = SupportCallsMediaSessionAdapter.blocked(support.SupportMicPermission.denied);
    expect(await blocked.audioRoutes(), isEmpty);
    expect(() => blocked.setAudioRoute(support.SupportAudioRoute.speaker), throwsA(isA<PlatformException>()));
  });

  test('initial audio route sent during start reaches a late SDK listener', () async {
    final session = await adapted();
    await Future<void>.delayed(Duration.zero);
    final seen = await session.events.take(2).toList();
    final route = seen.whereType<support.SupportAudioRouteEvent>().single;
    expect(route.current, support.SupportAudioRoute.receiver);
    expect(route.available, [support.SupportAudioRoute.receiver, support.SupportAudioRoute.speaker]);
    await session.leave();
  });

  test('rejects malformed joins', () {
    expect(() => CallMediaJoin.fromJson({'provider': 'cloudflare'}), throwsFormatException);
  });
}
