import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stackshift_support/stackshift_support.dart';

Map<String, dynamic> conversationJson(
  String id, {
  String state = 'open',
  int unread = 1,
}) => {
  'id': id,
  'state': state,
  'created_at': '2026-10-09T10:00:00Z',
  'last_activity_at': '2026-10-09T10:00:00Z',
  'unread_count': unread,
  'last_message_preview': 'Hello',
  'last_message_author_type': 'staff',
};
Map<String, dynamic> messageJson(
  String id,
  String body, {
  int sequence = 1,
  String author = 'staff',
}) => {
  'id': id,
  'conversation_id': 'a',
  'sequence': sequence,
  'body': body,
  'author_type': author,
  'created_at': '2026-10-09T10:00:00Z',
  'attachments': [],
};
http.Response jsonResponse(Object value, [int status = 200]) =>
    http.Response(jsonEncode(value), status);
StackshiftSupportClient testClient(
  Future<http.Response> Function(http.Request) handler,
) => StackshiftSupportClient(
  apiOrigin: Uri.parse('https://api.example.test'),
  publishableKey: 'pk',
  httpClient: MockClient(handler),
)..restore(const SupportSession('access', 'refresh'));
