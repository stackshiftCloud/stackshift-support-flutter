import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'call_media.dart';
import 'call_models.dart';
import 'client.dart';
import 'event_stream.dart';
import 'models.dart';

extension SupportCallApi on StackshiftSupportClient {
  String _call(String id) => '/calls/${Uri.encodeComponent(id)}';

  Future<SupportCallAvailability> callAvailability(
    String? conversationId,
  ) async => SupportCallAvailability.fromJson(
    await request(
      'GET',
      conversationId == null
          ? '/calls/availability'
          : '/calls/availability?${Uri(queryParameters: {'conversation_id': conversationId}).query}',
    ),
  );

  Future<SupportCall> startCall(
    String conversationId, {
    required String idempotencyKey,
    bool? recordingAccepted,
  }) async => SupportCall.fromJson(
    await request(
      'POST',
      '/conversations/${Uri.encodeComponent(conversationId)}/calls',
      body: {
        'media': 'audio',
        'recording_accepted': ?recordingAccepted,
      },
      idempotencyKey: idempotencyKey,
    ),
  );

  Future<SupportCall?> activeCall() async {
    final value = (await request('GET', '/calls/active'))['call'];
    return value is Map
        ? SupportCall.fromJson(Map<String, dynamic>.from(value))
        : null;
  }

  Future<SupportCall> callDetail(String id) async =>
      SupportCall.fromJson(await request('GET', _call(id)));

  Future<SupportCallJoin> joinCall(String id, {String? deviceLabel}) async =>
      SupportCallJoin.fromJson(
        await request(
          'POST',
          '${_call(id)}/join',
          body: {'device_label': ?deviceLabel},
        ),
      );

  Future<SupportCallJoin> moveCallHere(String id) async =>
      SupportCallJoin.fromJson(
        await request('POST', '${_call(id)}/move-here', body: {}),
      );

  Future<SupportCall> handoverCall(String id) async => SupportCall.fromJson(
    await request('POST', '${_call(id)}/handover', body: {}),
  );

  Future<void> stillHere(String id) =>
      request('POST', '${_call(id)}/still-here', body: {});

  Future<SupportCall> endCall(String id, String reason) async =>
      SupportCall.fromJson(
        await request('POST', '${_call(id)}/end', body: {'reason': reason}),
      );

  Future<void> declineCall(String id) =>
      request('POST', '${_call(id)}/decline', body: {});

  Future<void> rateCall(String id, bool helpful) =>
      request('POST', '${_call(id)}/rating', body: {'helpful': helpful});

  Future<List<SupportCallSegment>> callTranscript(String id) async {
    final segments = (await request(
      'GET',
      '${_call(id)}/transcript',
    ))['segments'];
    return (segments is List ? segments : const [])
        .whereType<Map>()
        .map(
          (item) =>
              SupportCallSegment.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<SupportCallbackSlots> callbackSlots(String date) async =>
      SupportCallbackSlots.fromJson(
        await request(
          'GET',
          '/calls/callback-slots?${Uri(queryParameters: {'date': date}).query}',
        ),
      );

  Future<SupportCallback> bookCallback(
    String conversationId, {
    required String kind,
    DateTime? scheduledFor,
    required String idempotencyKey,
  }) async => SupportCallback.fromJson(
    await request(
      'POST',
      '/conversations/${Uri.encodeComponent(conversationId)}/callbacks',
      body: {
        'kind': kind,
        'scheduled_for': ?scheduledFor?.toUtc().toIso8601String(),
      },
      idempotencyKey: idempotencyKey,
    ),
  );

  Future<SupportCallback?> activeCallback() async {
    final value = (await request('GET', '/callbacks/active'))['callback'];
    return value is Map
        ? SupportCallback.fromJson(Map<String, dynamic>.from(value))
        : null;
  }

  Future<void> cancelCallback(String id) =>
      request('DELETE', '/callbacks/${Uri.encodeComponent(id)}');

  SupportCallMediaOptions callMediaOptions(
    String callId, {
    String? inputDeviceId,
  }) => SupportCallMediaOptions(
    callId: callId,
    inputDeviceId: inputDeviceId,
    api: SupportCallMediaApi(
      baseUrl: apiOrigin.resolve('/support/native/v1').toString(),
      headers: callMediaHeaders,
    ),
  );

  Future<Map<String, String>> callMediaHeaders() async {
    final session = currentSession;
    return {
      if (session != null) 'Authorization': 'Bearer ${session.accessToken}',
    };
  }

  Stream<SupportCallLiveEvent> callEvents(String id) {
    final abort = Completer<void>();
    late final StreamController<SupportCallLiveEvent> controller;
    Future<void> run() async {
      final session = currentSession;
      if (session == null) {
        await controller.close();
        return;
      }
      final request = http.AbortableRequest(
        'GET',
        apiOrigin.resolve('/support/native/v1${_call(id)}/events'),
        abortTrigger: abort.future,
      )..followRedirects = false;
      request.headers.addAll({
        'Authorization': 'Bearer ${session.accessToken}',
        'Accept': 'text/event-stream',
        'Cache-Control': 'no-cache',
      });
      try {
        final response = await sendStreaming(request);
        if (response.statusCode < 200 || response.statusCode >= 300) {
          unawaited(response.stream.listen(null).cancel());
          throw SupportRequestException(response.statusCode);
        }
        final parser = SupportEventParser();
        await for (final chunk in response.stream.transform(utf8.decoder)) {
          for (final frame in parser.add(chunk)) {
            final event = _liveEvent(frame);
            if (event != null && !controller.isClosed) controller.add(event);
          }
        }
      } catch (error) {
        if (!abort.isCompleted && !controller.isClosed) {
          controller.addError(error);
        }
      } finally {
        if (!controller.isClosed) await controller.close();
      }
    }

    controller = StreamController<SupportCallLiveEvent>(
      onListen: () => unawaited(run()),
      onCancel: () {
        if (!abort.isCompleted) abort.complete();
      },
    );
    return controller.stream;
  }
}

SupportCallLiveEvent? _liveEvent(SupportEventFrame frame) {
  if (frame.event == 'reconnect') return const SupportCallStreamReconnect();
  final Map<String, dynamic> value;
  try {
    final decoded = jsonDecode(frame.data);
    if (decoded is! Map) return null;
    value = Map<String, dynamic>.from(decoded);
  } catch (_) {
    return null;
  }
  return switch (frame.event) {
    'call.transcript' => SupportCallTranscriptEvent(
      SupportCallSegment.fromJson(value),
    ),
    'call.silence_warning' when value['seconds_left'] is num =>
      SupportCallSilenceEvent((value['seconds_left'] as num).toInt()),
    _ => null,
  };
}
