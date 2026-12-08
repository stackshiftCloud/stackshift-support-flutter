import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stackshift_support/stackshift_support.dart';
import 'package:stackshift_support/src/case_view.dart';
import 'fixture.dart';

Map<String, Object?> caseJson([String id = 'a']) => {
  'case': {
    'id': 'case',
    'conversation_id': id,
    'state': 'waiting_for_approval',
    'engineering_status': 'waiting_deployment',
    'revision': 2,
    'questions': [],
    'deadline_at': '2099-01-01T00:00:00Z',
  },
  'confirmations': [
    {
      'receipt_id': 'receipt',
      'revision': 7,
      'operation': 'repair',
      'arguments': {'enabled': true, 'count': 3},
      'expires_at': '2099-01-01T00:00:00Z',
    },
  ],
};
void main() {
  test(
    'exact confirmation revision and no body; stale blocks direct retry',
    () async {
      final requests = <http.Request>[];
      final client = testClient((request) async {
        requests.add(request);
        return request.method == 'POST'
            ? jsonResponse({
                'error': {'code': 'stale_revision'},
              }, 409)
            : jsonResponse(caseJson());
      });
      final controller = SupportConversationController(client, 'a');
      await controller.refreshCase();
      expect(
        controller.caseStatus!.currentCase!.engineeringStatus,
        "waiting_deployment",
      );
      final receipt = controller.caseStatus!.confirmations.single;
      await controller.confirmCase(receipt);
      expect(controller.caseError, isTrue);
      await controller.confirmCase(receipt);
      final post = requests.where((r) => r.method == 'POST').single;
      expect(post.headers['If-Match'], '7');
      expect(post.body, isEmpty);
      expect(
        post.url.path,
        endsWith('/conversations/a/case/confirmations/receipt'),
      );
      client.destroy();
      expect(controller.caseStatus, isNull);
      controller.dispose();
      client.dispose();
    },
  );
  test(
    'foreign projection rejected and disposed lookup cannot publish',
    () async {
      final client = testClient((_) async => jsonResponse(caseJson('other')));
      await expectLater(client.caseStatus('a'), throwsFormatException);
      client.dispose();
      final pending = Completer<http.Response>();
      final delayed = testClient((_) => pending.future);
      final controller = SupportConversationController(delayed, 'a');
      final work = controller.refreshCase();
      controller.dispose();
      pending.complete(jsonResponse(caseJson()));
      await work;
      expect(controller.caseStatus, isNull);
      delayed.dispose();
    },
  );
  testWidgets(
    'French narrow confirmation shows exact arguments and accessible action',
    (tester) async {
      final client = testClient((_) async => jsonResponse(caseJson()));
      final controller = SupportConversationController(client, 'a');
      await controller.refreshCase();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: SingleChildScrollView(
                child: SupportCaseView(controller: controller, language: 'fr'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Confirmer cette action'), findsOneWidget);
      expect(find.text('enabled: true'), findsOneWidget);
      expect(find.text('repair'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      client.dispose();
    },
  );
}
