import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stackshift_support/stackshift_support.dart';

const roomId = '0b7d6c1e-2f43-4a51-9d1c-3e6f8a9b0c11';
const otherRoomId = '7f1e2d3c-4b5a-4968-8776-5a4b3c2d1e0f';

class FakeSupportServer {
  FakeSupportServer(this.handler, {SupportSessionStorage? storage}) {
    client = StackshiftSupportClient(
      apiOrigin: Uri.parse('https://api.example.test'),
      publishableKey: 'pk',
      httpClient: MockClient.streaming(_send),
      sessionStorage: storage ?? SupportMemorySessionStorage(),
    )..restore(const SupportSession('access', 'refresh'));
  }
  final Future<http.Response> Function(http.Request request) handler;
  late final StackshiftSupportClient client;
  final requests = <http.BaseRequest>[];
  final streams = <StreamController<List<int>>>[];
  int eventStatus = 200;

  List<http.BaseRequest> get eventRequests =>
      requests.where((r) => r.url.path.endsWith('/events')).toList();
  List<http.BaseRequest> get apiRequests =>
      requests.where((r) => !r.url.path.endsWith('/events')).toList();

  Future<http.StreamedResponse> _send(
    http.BaseRequest request,
    http.ByteStream body,
  ) async {
    requests.add(request);
    if (request.url.path.endsWith('/events')) {
      if (eventStatus != 200) {
        return http.StreamedResponse(const Stream.empty(), eventStatus);
      }
      final stream = StreamController<List<int>>();
      streams.add(stream);
      return http.StreamedResponse(stream.stream, 200);
    }
    final copy = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..bodyBytes = await body.toBytes();
    final response = await handler(copy);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
    );
  }

  void emit(String text) => streams.last.add(utf8.encode(text));

  void emitEvent(
    String id,
    String type,
    String resourceType,
    String resourceId, [
    Map<String, dynamic> payload = const {},
  ]) => emit(
    'id: $id\nevent: $type\ndata: ${jsonEncode({'id': id, 'publication_sequence': 1, 'event_type': type, 'audience': 'customer', 'resource_type': resourceType, 'resource_id': resourceId, 'payload': payload, 'occurred_at': '2026-10-12T09:00:00Z'})}\n\n',
  );
}
