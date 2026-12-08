import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/stackshift_support.dart';

SupportEventFrame frame(
  String type,
  String resourceType,
  String resourceId, [
  Map<String, dynamic> payload = const {},
]) => SupportEventFrame(
  id: 'cursor-1',
  event: type,
  data: jsonEncode({
    'id': 'e1',
    'publication_sequence': 4,
    'event_type': type,
    'audience': 'customer',
    'resource_type': resourceType,
    'resource_id': resourceId,
    'payload': payload,
    'occurred_at': '2026-10-12T09:00:00Z',
  }),
);

void main() {
  test('parses split chunks, multi-line data, comments and CRLF', () {
    final parser = SupportEventParser();
    final frames = [
      ...parser.add(': heartbeat\r\n\r\nid: c'),
      ...parser.add('1\r\nevent: ready\r\ndata: {}\r'),
      ...parser.add('\n\r\nevent:message.created\ndata: line one\ndata:'),
      ...parser.add('  two\n\n\n'),
      ...parser.add('id: trailing'),
    ];
    expect(frames, hasLength(2));
    expect(frames[0].id, 'c1');
    expect(frames[0].event, 'ready');
    expect(frames[0].data, '{}');
    expect(frames[1].id, isNull);
    expect(frames[1].event, 'message.created');
    expect(frames[1].data, 'line one\n two');
  });

  test('classifies control frames', () {
    for (final event in ['ready', 'watermark']) {
      final action = classifySupportEvent(
        SupportEventFrame(id: 'c9', event: event, data: '{}'),
      );
      expect(action.kind, SupportEventKind.cursor);
      expect(action.cursor, 'c9');
    }
    expect(
      classifySupportEvent(
        const SupportEventFrame(event: 'reconnect', data: '{}'),
      ).kind,
      SupportEventKind.reconnect,
    );
    expect(
      classifySupportEvent(
        const SupportEventFrame(
          event: 'resync_required',
          data: '{"code":"resync_required"}',
        ),
      ).kind,
      SupportEventKind.resync,
    );
    expect(
      classifySupportEvent(
        const SupportEventFrame(event: 'access_revoked', data: '{}'),
      ).kind,
      SupportEventKind.revoked,
    );
  });

  test('classifies resource events and keeps cursors for ignored ones', () {
    final created = classifySupportEvent(
      frame('message.created', 'message', 'm1', {'conversation_id': 'c'}),
    );
    expect(created.kind, SupportEventKind.messages);
    expect(created.conversationId, 'c');
    expect(created.redacted, isFalse);
    expect(created.cursor, 'cursor-1');
    expect(
      classifySupportEvent(
        frame('message.redacted', 'message', 'm1', {'conversation_id': 'c'}),
      ).redacted,
      isTrue,
    );
    final conversation = classifySupportEvent(
      frame('conversation.updated', 'conversation', 'c2'),
    );
    expect(conversation.kind, SupportEventKind.conversation);
    expect(conversation.conversationId, 'c2');
    final caseUpdate = classifySupportEvent(
      frame('case.updated', 'case', 'k1', {'conversation_id': 'c3'}),
    );
    expect(caseUpdate.kind, SupportEventKind.caseUpdated);
    expect(caseUpdate.conversationId, 'c3');
    for (final ticket in [
      frame('ticket.created', 'ticket', 't1'),
      frame('ticket_update.created', 'ticket_update', 'u1'),
      frame('ticket.custom', 'other', 'x'),
    ]) {
      expect(classifySupportEvent(ticket).kind, SupportEventKind.tickets);
    }
    for (final ignored in [
      frame('message.created', 'message', 'm1'),
      frame('contact.updated', 'contact', 'x'),
      const SupportEventFrame(id: 'c5', event: 'message.created', data: '{'),
    ]) {
      final action = classifySupportEvent(ignored);
      expect(action.kind, SupportEventKind.ignored);
      expect(action.cursor, isNotNull);
    }
  });
}
