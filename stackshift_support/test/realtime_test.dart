import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';
import 'stream_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (_) async => 'Africa/Lagos',
        );
  });
  Future<http.Response> room(http.Request request) async {
    final path = request.url.path;
    if (request.method == 'PUT') return jsonResponse({});
    if (path.endsWith('/case')) return jsonResponse({}, 404);
    if (path.endsWith('/conversations')) {
      return jsonResponse({
        'items': [conversationJson(roomId)],
        'total_unread_count': 1,
      });
    }
    if (path.endsWith('/messages')) {
      final after = request.url.queryParameters['after_sequence'];
      return jsonResponse({
        'items': [
          if (after == null) messageJson('m1', 'Reply 1'),
          if (after == '1') messageJson('m2', 'Reply 2', sequence: 2),
        ],
      });
    }
    return jsonResponse(conversationJson(roomId));
  }

  testWidgets('message events fetch only newer messages and the list', (
    tester,
  ) async {
    final server = FakeSupportServer(room);
    await tester.pumpWidget(
      MaterialApp(
        home: StackshiftMessengerView(
          client: server.client,
          initialConversationId: roomId,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(server.streams, hasLength(1));
    expect(server.client.realtime.connected, isTrue);
    server.requests.clear();
    server.emitEvent('c1', 'message.created', 'message', 'm2', {
      'conversation_id': roomId,
    });
    await tester.pumpAndSettle();
    final paths = server.apiRequests.map((r) => r.url.toString()).toList();
    expect(
      paths,
      contains(
        'https://api.example.test/support/native/v1/conversations/$roomId/messages?after_sequence=1&locale=en',
      ),
    );
    expect(
      paths,
      contains(
        'https://api.example.test/support/native/v1/conversations?locale=en',
      ),
    );
    expect(
      paths.where((p) => p.endsWith('/$roomId/messages?locale=en')),
      isEmpty,
      reason: 'no full message reload',
    );
    expect(find.text('Reply 2'), findsOneWidget);
    expect(
      server.apiRequests.where((r) => r.method == 'PUT').map((r) => r.url.path),
      contains(endsWith('/read-position')),
    );
    expect(server.client.eventCursor, 'c1');
    server.requests.clear();
    server.emitEvent('c2', 'message.created', 'message', 'x', {
      'conversation_id': otherRoomId,
    });
    await tester.pumpAndSettle();
    expect(server.apiRequests.map((r) => r.url.path), [
      '/support/native/v1/conversations',
    ]);
    server.requests.clear();
    await tester.pump(const Duration(seconds: 65));
    expect(server.requests, isEmpty, reason: 'no polling while connected');
    await tester.pumpWidget(const SizedBox());
    expect(server.client.realtime.connected, isFalse);
    server.client.dispose();
  });

  testWidgets('case events refresh only that conversation case status', (
    tester,
  ) async {
    final server = FakeSupportServer(room);
    final controller = SupportConversationController(server.client, roomId)
      ..start();
    await tester.pump();
    await tester.pump();
    expect(controller.initialized, isTrue);
    server.requests.clear();
    server.emitEvent('c1', 'case.updated', 'case', 'case-1', {
      'conversation_id': roomId,
    });
    await tester.pump();
    await tester.pump();
    expect(server.apiRequests.map((r) => r.url.path), [
      '/support/native/v1/conversations/$roomId/case',
    ]);
    server.requests.clear();
    server.emitEvent('c2', 'case.updated', 'case', 'case-2', {
      'conversation_id': otherRoomId,
    });
    await tester.pump();
    expect(server.apiRequests, isEmpty);
    controller.dispose();
    server.client.dispose();
  });

  testWidgets('background closes the stream and resume reconnects', (
    tester,
  ) async {
    final server = FakeSupportServer(room);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StackshiftConversationView(
            client: server.client,
            conversationId: roomId,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(server.eventRequests, hasLength(1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(server.client.realtime.connected, isFalse);
    server.requests.clear();
    await tester.pump(const Duration(seconds: 65));
    expect(server.requests, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(server.eventRequests, hasLength(1));
    expect(server.client.realtime.connected, isTrue);
    await tester.pumpWidget(const SizedBox());
    server.client.dispose();
  });

  testWidgets('fallback polls only while disconnected and resumes cursor', (
    tester,
  ) async {
    final server = FakeSupportServer((_) async => jsonResponse({}));
    var polls = 0;
    final subscription = server.client.realtime.subscribe(
      onEvent: (_) {},
      onPoll: () => polls++,
    );
    await tester.pump();
    server.emit(': heartbeat\n\nid: c1\nevent: ready\ndata: {}\n\n');
    await tester.pump();
    expect(server.client.eventCursor, 'c1');
    await tester.pump(const Duration(seconds: 61));
    expect(polls, 0);
    server.eventStatus = 503;
    await server.streams.last.close();
    await tester.pump();
    expect(server.client.realtime.connected, isFalse);
    await tester.pump(const Duration(seconds: 31));
    expect(polls, greaterThanOrEqualTo(1));
    server.eventStatus = 200;
    await tester.pump(const Duration(seconds: 31));
    expect(server.client.realtime.connected, isTrue);
    expect(server.eventRequests.last.headers['Last-Event-ID'], 'c1');
    final settled = polls;
    await tester.pump(const Duration(seconds: 61));
    expect(polls, settled);
    subscription.cancel();
    server.client.dispose();
  });

  testWidgets('reconnect keeps the cursor; resync drops it', (tester) async {
    final server = FakeSupportServer((_) async => jsonResponse({}));
    final actions = <SupportEventKind>[];
    final subscription = server.client.realtime.subscribe(
      onEvent: (action) => actions.add(action.kind),
      onPoll: () {},
    );
    await tester.pump();
    expect(server.eventRequests.single.headers['Last-Event-ID'], isNull);
    server.emit('id: c1\nevent: watermark\ndata: {}\n\n');
    server.emit('event: reconnect\ndata: {}\n\n');
    await tester.pump();
    expect(server.eventRequests, hasLength(2));
    expect(server.eventRequests.last.headers['Last-Event-ID'], 'c1');
    server.emitEvent('c2', 'ticket.updated', 'ticket', 't1');
    server.emit('event: resync_required\ndata: {"code":"resync_required"}\n\n');
    await tester.pump();
    expect(server.eventRequests, hasLength(3));
    expect(server.eventRequests.last.headers['Last-Event-ID'], isNull);
    expect(actions, [SupportEventKind.resync]);
    expect(server.client.ticketsChanged.value, 2);
    subscription.cancel();
    server.client.dispose();
  });

  testWidgets('401 on connect and access_revoked each refresh once', (
    tester,
  ) async {
    var refreshes = 0;
    late FakeSupportServer server;
    server = FakeSupportServer((request) async {
      refreshes++;
      server.eventStatus = 200;
      return jsonResponse({
        'access_token': 'access-$refreshes',
        'refresh_token': 'refresh-$refreshes',
      });
    });
    server.eventStatus = 401;
    final subscription = server.client.realtime.subscribe(
      onEvent: (_) {},
      onPoll: () {},
    );
    await tester.pump();
    await tester.pump();
    expect(refreshes, 1);
    expect(
      server.eventRequests.last.headers['Authorization'],
      'Bearer access-1',
    );
    server.emit('event: access_revoked\ndata: {}\n\n');
    await tester.pump();
    await tester.pump();
    expect(refreshes, 2);
    expect(
      server.eventRequests.last.headers['Authorization'],
      'Bearer access-2',
    );
    expect(server.client.realtime.connected, isTrue);
    subscription.cancel();
    server.client.dispose();
  });

  testWidgets('rejected refresh stops the stream until a new session', (
    tester,
  ) async {
    final server = FakeSupportServer((_) async => jsonResponse({}, 401));
    server.eventStatus = 403;
    final subscription = server.client.realtime.subscribe(
      onEvent: (_) {},
      onPoll: () {},
    );
    await tester.pump();
    await tester.pump();
    expect(server.client.isAuthenticated, isFalse);
    final attempts = server.eventRequests.length;
    await tester.pump(const Duration(seconds: 120));
    expect(server.eventRequests, hasLength(attempts));
    server.eventStatus = 200;
    server.client.restore(const SupportSession('next', 'next-refresh'));
    await tester.pump();
    expect(server.eventRequests.last.headers['Authorization'], 'Bearer next');
    subscription.cancel();
    server.client.dispose();
  });
}
