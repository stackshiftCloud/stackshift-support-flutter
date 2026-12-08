import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stackshift_support/src/widgets.dart' show supportTintIndex;
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';

void main() {
  testWidgets('home uses bootstrap branding, presence and quick questions', (
    tester,
  ) async {
    final sent = <String>[];
    final client = testClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/bootstrap')) {
        return jsonResponse({
          'brand_name': 'Acme',
          'show_attribution': true,
          'messenger': {
            'primary_color': '#22c55e',
            'quick_questions': {
              'en': ['Is there an outage right now?'],
            },
          },
        });
      }
      if (path.endsWith('/availability')) {
        expect(request.url.queryParameters['locale'], 'en');
        return jsonResponse({
          'open': true,
          'team': {
            'members': [
              {'display_name': 'Tolu', 'avatar_url': null},
            ],
            'reply_time_label': 'Replies in about 5 min',
          },
          'ai': {'answers_now': true},
        });
      }
      if (path.endsWith('/profile')) {
        return jsonResponse({'display_name': 'Ada Obi'});
      }
      if (request.method == 'POST' && path.endsWith('/conversations')) {
        sent.add(jsonDecode(request.body)['body'] as String);
        return jsonResponse({
          'conversation': conversationJson('new-id'),
          'message': messageJson('m', sent.last, author: 'contact'),
        });
      }
      if (request.method == 'PUT') return jsonResponse({});
      if (path.endsWith('/conversations')) {
        return jsonResponse({'items': [], 'total_unread_count': 0});
      }
      if (path.endsWith('/messages')) return jsonResponse({'items': []});
      return jsonResponse(conversationJson('new-id'));
    });
    await tester.pumpWidget(
      MaterialApp(home: StackshiftMessengerView(client: client)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Acme'), findsOneWidget);
    expect(find.text('Hi Ada'), findsOneWidget);
    expect(find.text('Checks your account and answers now'), findsOneWidget);
    expect(find.text('Replies in about 5 min'), findsOneWidget);
    expect(find.text('T'), findsOneWidget);
    expect(find.text('Powered by StackShift'), findsOneWidget);
    final fab = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(fab.selectedIndex, 0);
    await tester.tap(find.text('Is there an outage right now?'));
    await tester.pumpAndSettle();
    expect(sent, ['Is there an outage right now?']);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });

  testWidgets('continue card wait uses reply_minutes only', (tester) async {
    for (final label in ['about 4 min', null]) {
      final client = testClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/availability')) {
          return jsonResponse({
            'open': true,
            'team': {'members': [], 'reply_minutes': 5},
          });
        }
        if (path.endsWith('/conversations')) {
          return jsonResponse({
            'items': [
              {
                ...conversationJson('a'),
                'title': 'Timing out',
                'ai_state': 'waiting_for_person',
                'handover': {
                  'handed_over_at': '2026-10-09T10:30:00Z',
                  'checks': [],
                  'expected_wait_label': label,
                },
              },
            ],
            'total_unread_count': 1,
          });
        }
        if (request.method == 'PUT') return jsonResponse({});
        return jsonResponse({});
      });
      await tester.pumpWidget(
        MaterialApp(home: StackshiftMessengerView(client: client)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('· about 5 min'), findsOneWidget);
      expect(find.textContaining('about 4 min'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      client.dispose();
    }
  });

  testWidgets('continue and messages keep the server order', (tester) async {
    final client = testClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/conversations')) {
        return jsonResponse({
          'items': [
            {
              ...conversationJson('r', state: 'resolved'),
              'title': 'Refund',
              'last_activity_at': '2026-10-09T12:00:00Z',
            },
            {
              ...conversationJson('a'),
              'title': 'Timing out',
              'ai_state': 'answering',
              'created_at': '2026-10-09T08:00:00Z',
              'last_activity_at': '2026-10-09T11:00:00Z',
            },
            {
              ...conversationJson('b'),
              'title': 'Custom domain',
              'created_at': '2026-10-09T11:30:00Z',
              'last_activity_at': '2026-10-09T11:30:00Z',
            },
          ],
          'total_unread_count': 3,
        });
      }
      if (request.method == 'PUT') return jsonResponse({});
      return jsonResponse({});
    });
    await tester.pumpWidget(
      MaterialApp(home: StackshiftMessengerView(client: client)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Timing out'), findsOneWidget);
    expect(find.text('Answered by AI'), findsOneWidget);
    expect(find.text('Custom domain'), findsNothing);
    await tester.tap(find.text('Messages').last);
    await tester.pumpAndSettle();
    final tops = [
      'Refund',
      'Timing out',
      'Custom domain',
    ].map((title) => tester.getTopLeft(find.text(title)).dy).toList();
    expect(tops[0] < tops[1] && tops[1] < tops[2], isTrue);
    expect(supportTintIndex(' Ada '), 1);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });

  testWidgets('thread shows checks, handover, identity card and wait strip', (
    tester,
  ) async {
    final client = testClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/profile')) return jsonResponse({'identified': false});
      if (request.method == 'PUT') return jsonResponse({});
      if (path.endsWith('/messages')) {
        expect(request.url.queryParameters['locale'], 'en');
        return jsonResponse({
          'items': [
            messageJson('m1', 'Server is slow', author: 'contact'),
            {
              ...messageJson('m2', 'Memory is high.', sequence: 2),
              'ai_generated': true,
              'ai_checks': [
                {'label': 'Server status', 'detail': 'Running, memory 92%'},
              ],
            },
          ],
        });
      }
      return jsonResponse({
        ...conversationJson('a'),
        'ai_state': 'waiting_for_person',
        'handover': {
          'handed_over_at': '2026-10-09T10:30:00Z',
          'checks': [
            {'label': 'Errors', 'detail': '214 timeouts'},
          ],
          'expected_wait_label': 'A person replies in about 4 min',
        },
      });
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StackshiftConversationView(
            client: client,
            conversationId: 'a',
            languageCode: 'en',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Checked your account'), findsOneWidget);
    expect(find.text('Running, memory 92%'), findsOneWidget);
    expect(find.text('Handed to the team'), findsOneWidget);
    expect(find.text('Errors: 214 timeouts'), findsOneWidget);
    expect(find.text('Where should we reply if you leave?'), findsOneWidget);
    expect(find.text('A person replies in about 4 min'), findsOneWidget);
    expect(find.text('That fixed it'), findsNothing);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Where should we reply if you leave?'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });

  testWidgets('quick replies send their text after an AI answer', (
    tester,
  ) async {
    final bodies = <String>[];
    final client = testClient((request) async {
      if (request.method == 'PUT') return jsonResponse({});
      if (request.method == 'POST') {
        bodies.add(jsonDecode(request.body)['body'] as String);
        return jsonResponse(
          messageJson('m3', bodies.last, sequence: 3, author: 'contact'),
        );
      }
      if (request.url.path.endsWith('/messages')) {
        return jsonResponse({
          'items': [
            {
              ...messageJson('m2', 'Try a rollback.', sequence: 2),
              'ai_generated': true,
            },
          ],
        });
      }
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
    await tester.tap(find.text('Talk to a person'));
    await tester.pumpAndSettle();
    expect(bodies, ['Talk to a person']);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });

  testWidgets('offline sends show the banner and keep the message waiting', (
    tester,
  ) async {
    final client = testClient((request) async {
      if (request.method == 'POST') throw http.ClientException('offline');
      if (request.method == 'PUT') return jsonResponse({});
      if (request.url.path.endsWith('/messages')) {
        return jsonResponse({'items': []});
      }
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
    await tester.enterText(find.byType(TextField), 'Still slow');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(
      find.text('You’re offline. Messages send when you’re back.'),
      findsOneWidget,
    );
    expect(find.text('Waiting to send'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });

  test('branding and availability decode optional fields', () {
    final branding = SupportBranding.fromJson({
      'brand_name': 'Acme',
      'messenger': {
        'locale': 'fr',
        'quick_questions': {
          'fr': ['Bonjour ?'],
        },
      },
    });
    expect(branding.questionsFor('pcm'), ['Bonjour ?']);
    expect(branding.showAttribution, isFalse);
    final empty = SupportAvailability.fromJson({});
    expect(empty.aiAnswersNow, isFalse);
    expect(empty.members, isEmpty);
    expect(
      supportPlainText('<p>One &amp; two</p><ul><li>Three</li></ul>'),
      'One & two\n\n• Three',
    );
  });
}
