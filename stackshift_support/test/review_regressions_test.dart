import 'dart:async';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';

class DelayedFilePicker extends FilePicker {
  DelayedFilePicker(this.stream);
  final Stream<List<int>> stream;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => FilePickerResult([
    PlatformFile(name: 'test.txt', size: 2, readStream: stream),
  ]);
}

void main() {
  test(
    'logout clears local identity and drafts before network revocation',
    () async {
      final pending = Completer<http.Response>();
      final client = testClient((request) {
        expect(request.url.path.endsWith('/logout'), isTrue);
        expect(request.headers['Authorization'], 'Bearer access');
        return pending.future;
      });
      client.drafts['a'] = SupportDraft()..body = 'private';
      final logout = client.logout();
      expect(client.isAuthenticated, isFalse);
      expect(client.drafts, isEmpty);
      pending.complete(jsonResponse({}));
      await logout;
      client.dispose();
    },
  );
  test('refresh revalidates old loaded redactions', () async {
    var redacted = false;
    final client = testClient((request) async {
      if (!request.url.path.endsWith('/messages'))
        return jsonResponse(conversationJson('a'));
      if (request.url.queryParameters.containsKey('before_sequence'))
        return jsonResponse({
          'items': [
            {
              ...messageJson('m1', 'private old body'),
              if (redacted) 'body': null,
              if (redacted) 'redacted_at': '2026-10-09T12:00:00Z',
            },
          ],
        });
      return jsonResponse({
        'items': [messageJson('m2', 'Latest', sequence: 2)],
        'previous_sequence': 2,
      });
    });
    final controller = SupportConversationController(client, 'a');
    await controller.refresh();
    await controller.older();
    redacted = true;
    await controller.refresh();
    expect(controller.messages.first.body, isEmpty);
    expect(controller.messages.first.redactedAt, isNotNull);
    expect(controller.messages.map((m) => m.sequence), [1, 2]);
    controller.dispose();
    client.dispose();
  });
  test('retained conversation refresh bridges new pages', () async {
    final cursors = <String?>[];
    final client = testClient((request) async {
      final cursor = request.url.queryParameters['cursor'];
      cursors.add(cursor);
      return jsonResponse(
        cursor == null
            ? {
                'items': [conversationJson('new')],
                'next_cursor': 'middle',
                'total_unread_count': 3,
              }
            : cursor == 'middle'
            ? {
                'items': [conversationJson('missed')],
                'next_cursor': 'known',
                'total_unread_count': 3,
              }
            : {
                'items': [conversationJson('old')],
                'next_cursor': 'older',
                'total_unread_count': 3,
              },
      );
    });
    final page = await client.retainedConversations('old');
    expect(page.items.map((m) => m.id), ['new', 'missed', 'old']);
    expect(page.nextCursor, 'older');
    expect(cursors, [null, 'middle', 'known']);
    client.dispose();
  });
  testWidgets('pre-mount notification intent opens its authorized conversation', (
    tester,
  ) async {
    final client = testClient((request) async {
      if (request.method == 'PUT') return jsonResponse({});
      if (request.url.path.endsWith('/conversations'))
        return jsonResponse({'items': []});
      if (request.url.path.endsWith('/messages'))
        return jsonResponse({
          'items': [messageJson('m1', 'Notification destination')],
        });
      return jsonResponse(conversationJson('a'));
    });
    client.handleDeepLink(
      Uri.parse(
        'stackshift-support://conversation/0b7d6c1e-2f43-4a51-9d1c-3e6f8a9b0c11',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: StackshiftMessengerView(client: client)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Notification destination'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
  testWidgets(
    'disposing during file read prevents reservation and draft mutation',
    (tester) async {
      FilePicker? original;
      try {
        original = FilePicker.platform;
      } catch (_) {}
      final stream = StreamController<List<int>>();
      FilePicker.platform = DelayedFilePicker(stream.stream);
      addTearDown(() {
        FilePicker.platform =
            original ?? DelayedFilePicker(const Stream.empty());
      });
      var reservations = 0;
      final client = testClient((request) async {
        if (request.url.path.endsWith('/attachments')) reservations++;
        if (request.method == 'PUT') return jsonResponse({});
        if (request.url.path.endsWith('/messages'))
          return jsonResponse({'items': []});
        return jsonResponse(conversationJson('a'));
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StackshiftConversationView(
              client: client,
              conversationId: 'a',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is SupportIcon && widget.glyph == SupportIconGlyph.attach,
        ),
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      stream.add([104, 105]);
      await stream.close();
      await tester.pump();
      expect(reservations, 0);
      expect(client.drafts['a']?.attachments, isEmpty);
      client.dispose();
    },
  );
  test(
    'cancelled upload stops after reservation even when injected HTTP ignores cancellation',
    () async {
      final pending = Completer<http.Response>();
      final cancellation = Completer<void>();
      var calls = 0;
      final client = testClient((request) {
        calls++;
        return pending.future;
      });
      final operation = client.uploadBytes(
        'a.txt',
        'text/plain',
        Uint8List.fromList([1]),
        cancellation: cancellation.future,
      );
      final rejected = expectLater(
        operation,
        throwsA(isA<SupportRequestException>()),
      );
      cancellation.complete();
      pending.complete(jsonResponse({'id': 'file'}));
      await rejected;
      expect(calls, 1);
      client.dispose();
    },
  );
  testWidgets(
    'redacted messages never expose attached filenames or download actions',
    (tester) async {
      final client = testClient((request) async {
        if (request.method == 'PUT') return jsonResponse({});
        if (request.url.path.endsWith('/messages'))
          return jsonResponse({
            'items': [
              {
                ...messageJson('m1', ''),
                'redacted_at': '2026-10-09T12:00:00Z',
                'attachments': [
                  {
                    'id': 'file',
                    'filename': 'private.pdf',
                    'state': 'ready',
                    'byte_size': 2,
                    'declared_content_type': 'application/pdf',
                  },
                ],
              },
            ],
          });
        return jsonResponse(conversationJson('a'));
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StackshiftConversationView(
              client: client,
              conversationId: 'a',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('private.pdf'), findsNothing);
      expect(find.text('Message removed'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      client.dispose();
    },
  );
}
