import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';
import 'stream_fixture.dart';

void main() {
  testWidgets('switching IDs rejects late responses and scopes drafts', (
    tester,
  ) async {
    final old = Completer<http.Response>();
    final client = testClient((request) async {
      if (request.method == 'PUT') return jsonResponse({});
      if (request.url.path.endsWith('/a/messages')) return old.future;
      if (request.url.path.endsWith('/b/messages'))
        return jsonResponse({
          'items': [messageJson('b1', 'Current conversation')],
        });
      return jsonResponse(
        conversationJson(request.url.path.endsWith('/a') ? 'a' : 'b'),
      );
    });
    Widget app(String id) => MaterialApp(
      home: Scaffold(
        body: StackshiftConversationView(client: client, conversationId: id),
      ),
    );
    await tester.pumpWidget(app('a'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Draft A');
    await tester.pumpWidget(app('b'));
    await tester.pumpAndSettle();
    expect(find.text('Current conversation'), findsOneWidget);
    expect(find.text('Draft A'), findsNothing);
    old.complete(
      jsonResponse({
        'items': [messageJson('a1', 'Wrong old response')],
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('Wrong old response'), findsNothing);
    expect(client.drafts['a']!.body, 'Draft A');
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
  testWidgets('list, new conversation and back navigation', (tester) async {
    var created = false;
    final client = testClient((request) async {
      if (request.url.path.endsWith('/bootstrap')) return jsonResponse({});
      if (request.method == 'POST') {
        created = true;
        expect(jsonDecode(request.body)['body'], 'Please help');
        return jsonResponse({
          'conversation': conversationJson('new-id'),
          'message': messageJson('first', 'Please help', author: 'contact'),
        });
      }
      if (request.method == 'PUT') return jsonResponse({});
      if (request.url.path.endsWith('/conversations'))
        return jsonResponse({
          'items': created ? [conversationJson('new-id')] : [],
          'total_unread_count': 2,
        });
      if (request.url.path.endsWith('/messages'))
        return jsonResponse({
          'items': [messageJson('first', 'Please help', author: 'contact')],
        });
      return jsonResponse(conversationJson('new-id'));
    });
    await tester.pumpWidget(
      MaterialApp(home: StackshiftMessengerView(client: client)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(find.text('No conversations yet'), findsOneWidget);
    await tester.tap(find.text('Ask a question'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Please help');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(created, isTrue);
    expect(find.text('Please help'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('Ask a question'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
  testWidgets('realtime replies save visible reads; background pauses', (
    tester,
  ) async {
    var count = 1;
    final reads = <int>[];
    final server = FakeSupportServer((request) async {
      if (request.method == 'PUT') {
        reads.add(jsonDecode(request.body)['sequence'] as int);
        return jsonResponse({});
      }
      if (request.url.path.endsWith('/messages')) {
        final after = int.tryParse(
          request.url.queryParameters['after_sequence'] ?? '0',
        )!;
        return jsonResponse({
          'items': [
            for (var n = after + 1; n <= count; n++)
              messageJson('m$n', 'Reply $n', sequence: n),
          ],
        });
      }
      return jsonResponse(conversationJson(roomId));
    });
    final client = server.client;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StackshiftConversationView(
            client: client,
            conversationId: roomId,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(reads, contains(1));
    count = 2;
    server.emitEvent('c1', 'message.created', 'message', 'm2', {
      'conversation_id': roomId,
    });
    await tester.pumpAndSettle();
    expect(find.text('Reply 2'), findsOneWidget);
    expect(reads, contains(2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    count = 3;
    await tester.pump(const Duration(seconds: 65));
    expect(find.text('Reply 3'), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Reply 3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
  testWidgets('retry sends the original body and keeps newer typing', (
    tester,
  ) async {
    var writes = 0;
    final bodies = <String>[];
    final client = testClient((request) async {
      if (request.method == 'POST') {
        writes++;
        bodies.add(request.body);
        return writes == 1
            ? jsonResponse({}, 503)
            : jsonResponse(messageJson('sent', 'First', author: 'contact'));
      }
      if (request.method == 'PUT') return jsonResponse({});
      if (request.url.path.endsWith('/messages'))
        return jsonResponse({
          'items': writes > 1
              ? [messageJson('sent', 'First', author: 'contact')]
              : [],
        });
      return jsonResponse(conversationJson('a'));
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StackshiftConversationView(client: client, conversationId: 'a'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'First');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Newer');
    await tester.tap(find.byTooltip('Retry original message'));
    await tester.pumpAndSettle();
    expect(bodies[0], bodies[1]);
    expect(find.text('Newer'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
  testWidgets('320px French long content, large text and session expiry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = testClient((request) async {
      if (request.method == 'PUT') return jsonResponse({});
      if (request.url.path.endsWith('/messages'))
        return jsonResponse({
          'items': [
            {...messageJson('m', 'Bonjour. ' * 30), 'ai_generated': true},
          ],
        });
      return jsonResponse(conversationJson('a'));
    });
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: StackshiftMessengerView(
          client: client,
          languageCode: 'fr',
          initialConversationId: 'a',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Assistant IA ·'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Retour'), findsOneWidget);
    client.destroy();
    await tester.pumpAndSettle();
    expect(find.textContaining('session a expiré'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
}
