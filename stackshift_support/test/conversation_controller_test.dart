import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';

void main() {
  test('uncertain retry freezes key/body and preserves newer draft', () async {
    final writes = <http.Request>[];
    final client = testClient((request) async {
      if (request.method == 'POST') {
        writes.add(request);
        if (writes.length == 1) return jsonResponse({}, 503);
        return jsonResponse(messageJson('sent', 'Original', author: 'contact'));
      }
      if (request.url.path.endsWith('/messages'))
        return jsonResponse({'items': []});
      return jsonResponse(conversationJson('a'));
    });
    final controller = SupportConversationController(client, 'a');
    await controller.refresh();
    controller.setBody('Original');
    await controller.send();
    controller.setBody('Newer draft');
    expect(controller.draft.intent, isNotNull);
    await controller.send();
    expect(
      writes[0].headers['Idempotency-Key'],
      writes[1].headers['Idempotency-Key'],
    );
    expect(writes[0].body, writes[1].body);
    expect(controller.draft.body, 'Newer draft');
    expect(controller.messages.single.body, 'Original');
    controller.dispose();
    client.dispose();
  });
  test(
    'definitive validation allows edited payload with a fresh key',
    () async {
      final writes = <http.Request>[];
      final client = testClient((request) async {
        if (request.method == 'POST') {
          writes.add(request);
          return jsonResponse({}, 422);
        }
        if (request.url.path.endsWith('/messages'))
          return jsonResponse({'items': []});
        return jsonResponse(conversationJson('a'));
      });
      final controller = SupportConversationController(client, 'a');
      await controller.refresh();
      controller.setBody('first');
      await controller.send();
      controller.setBody('edited');
      await controller.send();
      expect(
        writes[0].headers['Idempotency-Key'],
        isNot(writes[1].headers['Idempotency-Key']),
      );
      expect(jsonDecode(writes[1].body)['body'], 'edited');
      controller.dispose();
      client.dispose();
    },
  );
  test(
    'concurrent taps send once; completion never clears newer text',
    () async {
      final pending = Completer<http.Response>();
      var writes = 0;
      final client = testClient((request) async {
        if (request.method == 'POST') {
          writes++;
          return pending.future;
        }
        if (request.url.path.endsWith('/messages'))
          return jsonResponse({'items': []});
        return jsonResponse(conversationJson('a'));
      });
      final controller = SupportConversationController(client, 'a');
      await controller.refresh();
      controller.setBody('original');
      final send = controller.send();
      await controller.send();
      controller.setBody('newer');
      pending.complete(jsonResponse(messageJson('sent', 'original')));
      await send;
      expect(writes, 1);
      expect(controller.draft.body, 'newer');
      controller.dispose();
      client.dispose();
    },
  );
  test(
    'older history remains when reconnect catches up multiple pages',
    () async {
      var latest = 2;
      final client = testClient((request) async {
        if (!request.url.path.endsWith('/messages'))
          return jsonResponse(conversationJson('a'));
        final before = int.tryParse(
          request.url.queryParameters['before_sequence'] ?? '',
        );
        if (before != null)
          return jsonResponse({
            'items': [
              messageJson('m${before - 1}', 'Older', sequence: before - 1),
            ],
            if (before > 2) 'previous_sequence': before - 1,
          });
        return jsonResponse({
          'items': [messageJson('m$latest', 'Latest', sequence: latest)],
          'previous_sequence': latest,
        });
      });
      final controller = SupportConversationController(client, 'a');
      await controller.refresh();
      await controller.older();
      latest = 4;
      await controller.refresh();
      expect(controller.messages.map((m) => m.sequence), [1, 2, 3, 4]);
      expect(controller.previousSequence, isNull);
      controller.dispose();
      client.dispose();
    },
  );
  test(
    'resolved thread permits reopening; new thread supports attachment-only creation',
    () async {
      Map<String, dynamic>? payload;
      final client = testClient((request) async {
        if (request.method == 'POST') {
          payload = jsonDecode(request.body);
          return jsonResponse({
            'conversation': conversationJson('created'),
            'message': messageJson('first', ''),
          });
        }
        if (request.url.path.endsWith('/messages'))
          return jsonResponse({'items': []});
        return jsonResponse(conversationJson('a', state: 'resolved'));
      });
      final old = SupportConversationController(client, 'a');
      await old.refresh();
      expect(old.canSend, isTrue);
      final fresh = SupportConversationController(client, null);
      fresh.addAttachment(
        const SupportAttachment(
          id: 'file',
          filename: 'receipt.pdf',
          state: 'ready',
          byteSize: 20,
          contentType: 'application/pdf',
        ),
      );
      expect(await fresh.send(), 'created');
      expect(payload!['attachment_ids'], ['file']);
      expect(client.drafts.containsKey('new'), isFalse);
      expect(fresh.draft.attachments, isEmpty);
      old.dispose();
      fresh.dispose();
      client.dispose();
    },
  );
  test(
    'visible read fails safely, does not loop and retries after recovery',
    () async {
      var reads = 0;
      final client = testClient((request) async {
        if (request.method == 'PUT') {
          reads++;
          return jsonResponse({}, 503);
        }
        if (request.url.path.endsWith('/messages'))
          return jsonResponse({
            'items': [messageJson('m', 'hello')],
          });
        return jsonResponse(conversationJson('a'));
      });
      final controller = SupportConversationController(client, 'a');
      await controller.refresh();
      controller.setForeground(false);
      await controller.markVisibleRead();
      expect(reads, 0);
      controller.foreground = true;
      await controller.markVisibleRead();
      await controller.markVisibleRead();
      expect(reads, 1);
      expect(controller.readError, isNotNull);
      controller.dispose();
      client.dispose();
    },
  );
}
