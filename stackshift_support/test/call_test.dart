import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/src/call_copy.dart';
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';
import 'stream_fixture.dart';

class FakeCallSession implements SupportCallMediaSession {
  final controller = StreamController<SupportCallMediaEvent>.broadcast();
  int syncs = 0;
  bool left = false, muted = false;
  List<SupportAudioRoute> routes = const [
    SupportAudioRoute.receiver,
    SupportAudioRoute.speaker,
  ];
  final routed = <SupportAudioRoute>[];
  @override
  Stream<SupportCallMediaEvent> get events => controller.stream;
  @override
  void setMuted(bool value) => muted = value;
  @override
  void setInputDevice(String id) {}
  @override
  List<SupportAudioDevice> inputDevices() => const [
    SupportAudioDevice(id: 'mic', label: 'Phone microphone'),
  ];
  @override
  Future<void> startScreenShare() async {}
  @override
  void stopScreenShare() {}
  @override
  Future<void> syncTracks() async => syncs++;
  @override
  Future<List<SupportAudioRoute>> audioRoutes() async => routes;
  @override
  Future<void> setAudioRoute(SupportAudioRoute route) async =>
      routed.add(route);
  @override
  Future<void> leave() async => left = true;
}

class FakeCallEngine implements SupportCallMediaEngine {
  final session = FakeCallSession();
  SupportMediaJoin? join;
  SupportCallMediaOptions? options;
  @override
  Future<SupportCallMediaSession> start(
    SupportMediaJoin join,
    SupportCallMediaOptions options,
  ) async {
    this.join = join;
    this.options = options;
    return session;
  }
}

const callId = '11111111-2222-4333-8444-555555555555';

Map<String, dynamic> callJson({
  String state = 'ai',
  String? endedReason,
  bool callbackOffered = false,
  List<Map<String, dynamic>> participants = const [],
}) => {
  'id': callId,
  'conversation_id': roomId,
  'state': state,
  'answered_by': 'ai',
  'participants': participants,
  'started_at': '2026-12-06T10:00:00Z',
  'connected_at': '2026-12-06T10:00:02Z',
  'ended_at': null,
  'ended_reason': endedReason,
  'duration_seconds': 372,
  'recording': {'active': false, 'retention_days': 30},
  'screen_share': {'allowed': true, 'active': false},
  'ring': null,
  'reconnect': state == 'reconnecting'
      ? {'attempt': 2, 'max_attempts': 5}
      : null,
  'callback_offered': callbackOffered,
  'summary': {
    'status': 'ready',
    'bullets': ['The deploy failed.'],
  },
  'transcript_available': true,
};

Map<String, dynamic> availabilityJson({String state = 'open'}) => {
  'enabled': true,
  'state': state,
  'answered_by': 'ai',
  'hours_label': 'Monday to Friday, 9 am to 6 pm WAT',
  'open_until_label': 'Calls open until 6 pm WAT',
  'retry_after_seconds': null,
  'recording': {'enabled': false, 'retention_days': 30},
  'screen_share_allowed': true,
  'video_allowed': false,
  'callback': {'asap': true, 'slots': true},
  'ring_seconds': 45,
};

void main() {
  test('call models decode the contract shapes', () {
    final call = SupportCall.fromJson(
      callJson(
        state: 'reconnecting',
        participants: [
          {
            'id': 'p1',
            'kind': 'staff',
            'display_name': 'Ada Okafor',
            'avatar_url': null,
            'joined_at': '2026-12-06T10:01:00Z',
            'left_at': null,
          },
        ],
      ),
    );
    expect(call.reconnectAttempt, 2);
    final detailed = SupportCall.fromJson({
      ...callJson(state: 'reconnecting'),
      'reconnect': {
        'attempt': 1,
        'max_attempts': 5,
        'deadline_at': '2026-12-06T10:05:00Z',
        'reason': 'network_changed',
      },
    });
    expect(detailed.reconnectDeadlineAt, DateTime.utc(2026, 12, 6, 10, 5));
    expect(detailed.reconnectReason, 'network_changed');
    expect(
      SupportCallback.fromJson({
        'id': 'cb',
        'reminder_email': true,
      }).reminderEmail,
      isTrue,
    );
    expect(SupportCallback.fromJson({'id': 'cb'}).reminderEmail, isFalse);
    expect(call.reconnectMaxAttempts, 5);
    expect(call.person?.initials, 'AO');
    expect(call.summary, ['The deploy failed.']);
    final availability = SupportCallAvailability.fromJson(availabilityJson());
    expect(availability.visible, isTrue);
    expect(
      SupportCallAvailability.fromJson(
        availabilityJson(state: 'paused'),
      ).visible,
      isFalse,
    );
    final segment = SupportCallSegment.fromJson({
      'id': 's1',
      'call_id': callId,
      'speaker': {
        'kind': 'ai',
        'participant_id': null,
        'display_name': 'Assistant',
      },
      'text': '',
      'final': true,
      'started_ms': 40,
      'activity': {'label': 'Checked shop-api deploys and logs'},
    });
    expect(segment.activity, 'Checked shop-api deploys and logs');
    final frame = SupportEventFrame(
      id: '9',
      event: 'call.updated',
      data: jsonEncode({
        'event_type': 'call.updated',
        'resource_type': 'call',
        'resource_id': callId,
        'payload': callJson(),
      }),
    );
    final action = classifySupportEvent(frame);
    expect(action.kind, SupportEventKind.call);
    expect(action.eventType, 'call.updated');
    expect(action.payload['id'], callId);
  });

  test('call errors keep their details', () async {
    final client = testClient(
      (request) async => jsonResponse({
        'error': {
          'code': 'call_active_elsewhere',
          'message': 'a call is already active',
          'details': {'call_id': callId},
        },
      }, 409),
    );
    try {
      await client.startCall(roomId, idempotencyKey: 'k');
      fail('expected an error');
    } on SupportRequestException catch (error) {
      expect(error.code, 'call_active_elsewhere');
      expect(supportErrorCallId(error), callId);
    }
    client.dispose();
  });

  test('controller starts, joins, wires media and leaves on end', () async {
    final engine = FakeCallEngine();
    final calls = <String>[];
    final server = FakeSupportServer((request) async {
      final path = request.url.path;
      calls.add('${request.method} $path');
      if (path.endsWith('/bootstrap')) {
        return jsonResponse({
          'brand_name': 'Acme',
          'calls': {'enabled': true},
        });
      }
      if (path.endsWith('/calls/availability')) {
        expect(request.url.queryParameters['conversation_id'], roomId);
        return jsonResponse(availabilityJson());
      }
      if (path.endsWith('/calls/active')) return jsonResponse({'call': null});
      if (path.endsWith('/callbacks/active')) {
        return jsonResponse({'callback': null});
      }
      if (path.endsWith('/conversations/$roomId/calls')) {
        expect(request.headers['Idempotency-Key'], isNotEmpty);
        expect(jsonDecode(request.body)['media'], 'audio');
        return jsonResponse(callJson(state: 'connecting'), 201);
      }
      if (path.endsWith('/join')) {
        return jsonResponse({
          'call': callJson(state: 'ringing_ai'),
          'media': {
            'provider': 'cloudflare',
            'expires_at': '2026-12-06T11:00:00Z',
            'payload': {'session': 'x'},
          },
        });
      }
      if (path.endsWith('/transcript')) return jsonResponse({'segments': []});
      if (path.endsWith('/end')) {
        expect(jsonDecode(request.body)['reason'], 'caller_hangup');
        return jsonResponse(
          callJson(state: 'ended', endedReason: 'caller_hangup'),
        );
      }
      return jsonResponse({});
    });
    final client = server.client..callMedia = engine;
    final controller = SupportCallController(client);
    await controller.prepare(roomId);
    expect(controller.buttonVisible, isTrue);
    controller.openStart();
    expect(controller.showStartSheet, isTrue);
    await controller.start();
    expect(engine.join?.provider, 'cloudflare');
    expect(engine.options?.callId, callId);
    expect(
      (await engine.options!.api.headers())['Authorization'],
      'Bearer access',
    );
    expect(
      engine.options?.api.baseUrl,
      'https://api.example.test/support/native/v1',
    );
    expect(controller.phase, SupportCallPhase.connecting);
    await Future<void>.delayed(Duration.zero);
    expect(
      server.eventRequests.any(
        (r) => r.url.path.endsWith('/calls/$callId/events'),
      ),
      isTrue,
    );
    server.streams.first.add(
      utf8.encode(
        'id: 1\nevent: call.updated\ndata: ${jsonEncode({'event_type': 'call.updated', 'resource_type': 'call', 'resource_id': callId, 'payload': callJson()})}\n\n',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(controller.phase, SupportCallPhase.ai);
    expect(engine.session.syncs, greaterThan(0));
    engine.session.controller.add(
      const SupportMicPermissionEvent(SupportMicPermission.denied),
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.phase, SupportCallPhase.micBlocked);
    engine.session.controller.add(
      const SupportMicPermissionEvent(SupportMicPermission.granted),
    );
    engine.session.controller.add(
      const SupportCallConnectionEvent(SupportCallConnection.reconnecting),
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.phase, SupportCallPhase.reconnecting);
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    engine.session.controller
      ..add(
        SupportReconnectingEvent(
          deadlineAt: deadline,
          reason: SupportReconnectReason.networkChanged,
          network: SupportNetworkKind.cellular,
        ),
      )
      ..add(
        const SupportAudioRouteEvent(SupportAudioRoute.receiver, [
          SupportAudioRoute.receiver,
          SupportAudioRoute.speaker,
          SupportAudioRoute.bluetooth,
        ]),
      );
    await Future<void>.delayed(Duration.zero);
    expect(controller.reconnectDetail?.deadlineAt, deadline);
    expect(controller.speakerAvailable, isTrue);
    await controller.toggleSpeaker();
    expect(controller.audioRoute, SupportAudioRoute.speaker);
    await controller.toggleSpeaker();
    expect(controller.audioRoute, SupportAudioRoute.bluetooth);
    expect(engine.session.routed, [
      SupportAudioRoute.speaker,
      SupportAudioRoute.bluetooth,
    ]);
    engine.session.controller.add(
      const SupportAudioRouteEvent(SupportAudioRoute.receiver, [
        SupportAudioRoute.receiver,
      ]),
    );
    engine.session.controller.add(
      const SupportCallConnectionEvent(SupportCallConnection.connected),
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.speakerAvailable, isFalse);
    expect(controller.reconnectDetail, isNull);
    controller.minimise();
    expect(controller.minimised, isTrue);
    controller.restore();
    await controller.end();
    expect(engine.session.left, isTrue);
    expect(controller.phase, SupportCallPhase.ended);
    expect(calls, contains('POST /support/native/v1/calls/$callId/end'));
    client.restore(const SupportSession('rotated', 'refresh'));
    expect(
      (await engine.options!.api.headers())['Authorization'],
      'Bearer rotated',
    );
    controller.dispose();
    client.dispose();
  });

  testWidgets('no call button when calls are disabled or no engine', (
    tester,
  ) async {
    for (final enabled in [false, true]) {
      final client = testClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/bootstrap')) {
          return jsonResponse({
            'brand_name': 'Acme',
            'calls': {'enabled': enabled},
          });
        }
        if (path.endsWith('/calls/availability')) {
          return jsonResponse(availabilityJson());
        }
        if (path.endsWith('/calls/active')) return jsonResponse({'call': null});
        if (path.endsWith('/callbacks/active')) {
          return jsonResponse({'callback': null});
        }
        if (path.endsWith('/conversations')) {
          return jsonResponse({'items': [], 'total_unread_count': 0});
        }
        if (path.endsWith('/messages')) return jsonResponse({'items': []});
        if (path.endsWith('/availability')) return jsonResponse({'open': true});
        if (path.endsWith('/profile')) return jsonResponse({});
        return jsonResponse(conversationJson(roomId));
      });
      if (enabled) client.callMedia = FakeCallEngine();
      await tester.pumpWidget(
        MaterialApp(
          home: StackshiftMessengerView(
            client: client,
            initialConversationId: roomId,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byTooltip('Start a call'),
        enabled ? findsOneWidget : findsNothing,
      );
      if (enabled) {
        await tester.tap(find.byTooltip('Start a call'));
        await tester.pumpAndSettle();
        expect(find.text('Call Acme'), findsOneWidget);
        expect(find.text('Calls open until 6 pm WAT'), findsOneWidget);
        expect(find.text('Start voice call'), findsOneWidget);
        await tester.tap(find.text('Keep chatting'));
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox());
      client.dispose();
    }
  });

  test('rate limit wait reads in minutes, then rounded hours', () {
    final copy = SupportCallCopy('en');
    expect(copy.wait(20 * 60), '20 min');
    expect(copy.wait(60 * 60), 'about 1 hour');
    expect(copy.wait(1414 * 60), 'about 24 hours');
  });

  test('every call copy key has French and Pidgin text', () {
    const sameInFrench = {'assistant', 'waitMinutes'};
    const sameInPidgin = {
      'aiBadge',
      'you',
      'assistant',
      'teamOf',
      'waitMinutes',
      'waitHour',
      'waitHours',
    };
    for (final key in SupportCallText.values) {
      for (final value in [key.en, key.fr, key.pcm]) {
        expect(value.trim(), isNotEmpty, reason: key.name);
        expect(value.contains('—'), isFalse, reason: key.name);
      }
      expect(
        key.fr == key.en,
        sameInFrench.contains(key.name),
        reason: key.name,
      );
      expect(
        key.pcm == key.en,
        sameInPidgin.contains(key.name),
        reason: key.name,
      );
      final holes = RegExp(r'\{\w+\}');
      final names = holes.allMatches(key.en).map((m) => m[0]).toSet();
      expect(
        holes.allMatches(key.fr).map((m) => m[0]).toSet(),
        names,
        reason: key.name,
      );
      expect(
        holes.allMatches(key.pcm).map((m) => m[0]).toSet(),
        names,
        reason: key.name,
      );
    }
  });
}
