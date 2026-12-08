import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/src/conversation_tile.dart';
import 'package:stackshift_support/src/copy.dart';
import 'package:stackshift_support/src/widgets.dart';
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';

void main() {
  testWidgets('AI replies from the system author render as an AI group', (
    tester,
  ) async {
    final client = testClient((request) async {
      if (request.method == 'PUT') return jsonResponse({});
      if (request.url.path.endsWith('/messages')) {
        return jsonResponse({
          'items': [
            messageJson('m1', 'Timing out', author: 'contact'),
            {
              ...messageJson('m2', 'Roll back the deploy.', sequence: 2),
              'author_type': 'system',
              'ai_generated': true,
            },
            {
              ...messageJson('m3', 'Conversation reopened', sequence: 3),
              'author_type': 'system',
              'system_event': 'conversation.reopened',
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
          body: StackshiftConversationView(
            client: client,
            conversationId: 'a',
            languageCode: 'en',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final reply = tester.widget<SelectableText>(
      find.widgetWithText(SelectableText, 'Roll back the deploy.'),
    );
    expect(reply.data, 'Roll back the deploy.');
    expect(find.textContaining('AI assistant ·'), findsOneWidget);
    final line = tester.widget<Text>(find.text('Conversation reopened'));
    expect(line.textAlign, TextAlign.center);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });

  testWidgets('short threads start at the top with inline reply chips', (
    tester,
  ) async {
    final client = testClient((request) async {
      if (request.method == 'PUT') return jsonResponse({});
      if (request.url.path.endsWith('/messages')) {
        return jsonResponse({
          'items': [
            messageJson('m1', 'Timing out', author: 'contact'),
            {
              ...messageJson('m2', 'Roll back the deploy.', sequence: 2),
              'author_type': 'system',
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
          body: StackshiftConversationView(
            client: client,
            conversationId: 'a',
            languageCode: 'en',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fixed = tester.getRect(find.text('That fixed it'));
    final person = tester.getRect(find.text('Talk to a person'));
    expect(fixed.center.dy, person.center.dy);
    expect(person.left, greaterThan(fixed.right));
    expect(
      fixed.bottom,
      lessThan(tester.getTopLeft(find.byType(TextField)).dy - 100),
    );
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });

  testWidgets('header subline uses reply_minutes', (tester) async {
    final client = testClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/bootstrap'))
        return jsonResponse({'brand_name': 'Acme'});
      if (path.endsWith('/availability')) {
        return jsonResponse({
          'open': true,
          'team': {
            'reply_minutes': 5,
            'reply_time_label': 'Replies in about 5 min',
          },
          'ai': {'answers_now': true},
        });
      }
      if (path.endsWith('/profile')) return jsonResponse({});
      if (request.method == 'PUT') return jsonResponse({});
      if (path.endsWith('/conversations')) {
        return jsonResponse({'items': [], 'total_unread_count': 0});
      }
      if (path.endsWith('/messages')) return jsonResponse({'items': []});
      return jsonResponse(conversationJson('a'));
    });
    await tester.pumpWidget(
      MaterialApp(
        home: StackshiftMessengerView(
          client: client,
          initialConversationId: 'a',
          languageCode: 'en',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('AI answers now · team in about 5 min'), findsOneWidget);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('Reload'), findsOneWidget);
    expect(find.text('Latest messages'), findsOneWidget);
    await tester.tap(find.text('Reload'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });

  testWidgets('message rows prefix the author and use short times', (
    tester,
  ) async {
    final copy = SupportCopy('en');
    final ai = SupportConversation.fromJson({
      ...conversationJson('a'),
      'title': 'Timing out',
      'last_message_preview': 'Roll back.',
      'last_message_author_type': 'system',
      'last_message_ai_generated': true,
    });
    final staff = SupportConversation.fromJson({
      ...conversationJson('b'),
      'title': 'Refund',
      'last_message_preview': 'On its way.',
      'last_message_author_name': 'Ada Okafor',
    });
    expect(supportConversationSubtitle(ai, copy), 'AI: Roll back.');
    expect(supportConversationSubtitle(staff, copy), 'Ada: On its way.');
    expect(
      SupportAvailability.fromJson({
        'team': {'reply_minutes': 4},
      }).replyMinutes,
      4,
    );
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    final now = DateTime.now();
    expect(
      supportShortWhen(
        context,
        copy,
        now.subtract(const Duration(seconds: 20)),
      ),
      'now',
    );
    expect(
      supportShortWhen(context, copy, now.subtract(const Duration(minutes: 2))),
      '2 min',
    );
    final old = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 40));
    expect(
      supportShortWhen(context, copy, old),
      '${old.day} ${supportMonthShort('en', old.month)}',
    );
  });
}
