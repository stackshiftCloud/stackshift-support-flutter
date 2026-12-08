import 'call_media.dart';
import 'models.dart';

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};
String? _text(dynamic value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;
int _int(dynamic value, [int fallback = 0]) =>
    value is num ? value.toInt() : fallback;
int? _optionalInt(dynamic value) => value is num ? value.toInt() : null;
DateTime? _date(dynamic value) =>
    value is String ? DateTime.tryParse(value) : null;

class SupportCallAvailability {
  const SupportCallAvailability({
    this.enabled = false,
    this.state = 'paused',
    this.answeredBy = 'team',
    this.hoursLabel,
    this.openUntilLabel,
    this.retryAfterSeconds,
    this.recordingEnabled = false,
    this.retentionDays = 0,
    this.screenShareAllowed = false,
    this.callbackAsap = false,
    this.callbackSlots = false,
    this.ringSeconds = 45,
  });
  factory SupportCallAvailability.fromJson(Map<String, dynamic> value) {
    final recording = _map(value['recording']);
    final callback = _map(value['callback']);
    return SupportCallAvailability(
      enabled: value['enabled'] == true,
      state: _text(value['state']) ?? 'paused',
      answeredBy: _text(value['answered_by']) ?? 'team',
      hoursLabel: _text(value['hours_label']),
      openUntilLabel: _text(value['open_until_label']),
      retryAfterSeconds: _optionalInt(value['retry_after_seconds']),
      recordingEnabled: recording['enabled'] == true,
      retentionDays: _int(recording['retention_days']),
      screenShareAllowed: value['screen_share_allowed'] == true,
      callbackAsap: callback['asap'] == true,
      callbackSlots: callback['slots'] == true,
      ringSeconds: _int(value['ring_seconds'], 45),
    );
  }
  final bool enabled, recordingEnabled, screenShareAllowed;
  final bool callbackAsap, callbackSlots;
  final String state, answeredBy;
  final String? hoursLabel, openUntilLabel;
  final int? retryAfterSeconds;
  final int retentionDays, ringSeconds;
  bool get visible => enabled && state != 'paused';
  bool get canBookCallback => callbackAsap || callbackSlots;
}

class SupportCallParticipant {
  const SupportCallParticipant({
    required this.id,
    required this.kind,
    required this.displayName,
    this.avatarUrl,
    this.leftAt,
  });
  factory SupportCallParticipant.fromJson(Map<String, dynamic> value) =>
      SupportCallParticipant(
        id: _text(value['id']) ?? '',
        kind: _text(value['kind']) ?? 'staff',
        displayName: _text(value['display_name']) ?? '',
        avatarUrl: _text(value['avatar_url']),
        leftAt: _date(value['left_at']),
      );
  final String id, kind, displayName;
  final String? avatarUrl;
  final DateTime? leftAt;
  bool get present => leftAt == null;
  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2);
    final value = parts.map((part) => part[0].toUpperCase()).join();
    return value.isEmpty ? '?' : value;
  }
}

class SupportCall {
  const SupportCall({
    required this.id,
    required this.conversationId,
    required this.state,
    this.answeredBy = 'ai',
    this.participants = const [],
    this.startedAt,
    this.connectedAt,
    this.endedAt,
    this.endedReason,
    this.durationSeconds = 0,
    this.recordingActive = false,
    this.retentionDays = 0,
    this.screenShareAllowed = false,
    this.screenShareActive = false,
    this.ringAttempt,
    this.ringMaxAttempts,
    this.reconnectAttempt,
    this.reconnectMaxAttempts,
    this.reconnectDeadlineAt,
    this.reconnectReason,
    this.callbackOffered = false,
    this.summaryStatus = 'none',
    this.summary = const [],
    this.transcriptAvailable = false,
  });
  factory SupportCall.fromJson(Map<String, dynamic> value) {
    final recording = _map(value['recording']);
    final share = _map(value['screen_share']);
    final ring = value['ring'] is Map ? _map(value['ring']) : null;
    final reconnect = value['reconnect'] is Map
        ? _map(value['reconnect'])
        : null;
    final summary = _map(value['summary']);
    return SupportCall(
      id: _text(value['id']) ?? '',
      conversationId: _text(value['conversation_id']) ?? '',
      state: _text(value['state']) ?? 'connecting',
      answeredBy: _text(value['answered_by']) ?? 'ai',
      participants: List.unmodifiable(
        (value['participants'] is List ? value['participants'] as List : [])
            .whereType<Map>()
            .map((item) => SupportCallParticipant.fromJson(_map(item))),
      ),
      startedAt: _date(value['started_at']),
      connectedAt: _date(value['connected_at']),
      endedAt: _date(value['ended_at']),
      endedReason: _text(value['ended_reason']),
      durationSeconds: _int(value['duration_seconds']),
      recordingActive: recording['active'] == true,
      retentionDays: _int(recording['retention_days']),
      screenShareAllowed: share['allowed'] == true,
      screenShareActive: share['active'] == true,
      ringAttempt: ring == null ? null : _int(ring['attempt']),
      ringMaxAttempts: ring == null ? null : _int(ring['max_attempts']),
      reconnectAttempt: reconnect == null ? null : _int(reconnect['attempt']),
      reconnectMaxAttempts: reconnect == null
          ? null
          : _int(reconnect['max_attempts']),
      reconnectDeadlineAt: reconnect == null
          ? null
          : _date(reconnect['deadline_at']),
      reconnectReason: reconnect == null ? null : _text(reconnect['reason']),
      callbackOffered: value['callback_offered'] == true,
      summaryStatus: _text(summary['status']) ?? 'none',
      summary: List.unmodifiable(
        (summary['bullets'] is List ? summary['bullets'] as List : [])
            .map(_text)
            .whereType<String>(),
      ),
      transcriptAvailable: value['transcript_available'] == true,
    );
  }
  final String id, conversationId, state, answeredBy, summaryStatus;
  final List<SupportCallParticipant> participants;
  final DateTime? startedAt, connectedAt, endedAt;
  final String? endedReason;
  final int durationSeconds, retentionDays;
  final bool recordingActive, screenShareAllowed, screenShareActive;
  final int? ringAttempt, ringMaxAttempts;
  final int? reconnectAttempt, reconnectMaxAttempts;
  final DateTime? reconnectDeadlineAt;
  final String? reconnectReason;
  final bool callbackOffered, transcriptAvailable;
  final List<String> summary;
  bool get ended => state == 'ended';
  bool get active => !ended;
  SupportCallParticipant? get person {
    for (final item in participants.reversed) {
      if (item.kind == 'staff' && item.present) return item;
    }
    return null;
  }

  List<SupportCallParticipant> get staff =>
      participants.where((item) => item.kind == 'staff').toList();
}

class SupportCallSegment {
  const SupportCallSegment({
    required this.id,
    required this.speakerKind,
    required this.speakerName,
    required this.text,
    this.participantId,
    this.isFinal = false,
    this.startedMs = 0,
    this.activity,
  });
  factory SupportCallSegment.fromJson(Map<String, dynamic> value) {
    final speaker = _map(value['speaker']);
    final activity = _map(value['activity']);
    return SupportCallSegment(
      id: _text(value['id']) ?? '',
      speakerKind: _text(speaker['kind']) ?? 'system',
      speakerName: _text(speaker['display_name']) ?? '',
      participantId: _text(speaker['participant_id']),
      text: value['text'] is String ? value['text'] as String : '',
      isFinal: value['final'] == true,
      startedMs: _int(value['started_ms']),
      activity: _text(activity['label']),
    );
  }
  final String id, speakerKind, speakerName, text;
  final String? participantId, activity;
  final bool isFinal;
  final int startedMs;
}

class SupportCallback {
  const SupportCallback({
    required this.id,
    required this.conversationId,
    required this.kind,
    required this.state,
    this.scheduledFor,
    this.queuePosition,
    this.reminderEmail = false,
  });
  factory SupportCallback.fromJson(Map<String, dynamic> value) =>
      SupportCallback(
        id: _text(value['id']) ?? '',
        conversationId: _text(value['conversation_id']) ?? '',
        kind: _text(value['kind']) ?? 'asap',
        state: _text(value['state']) ?? 'waiting',
        scheduledFor: _date(value['scheduled_for']),
        queuePosition: _optionalInt(value['queue_position']),
        reminderEmail: value['reminder_email'] == true,
      );
  final String id, conversationId, kind, state;
  final DateTime? scheduledFor;
  final int? queuePosition;
  final bool reminderEmail;
  bool get waiting => state == 'waiting' || state == 'ringing';
}

class SupportCallbackSlot {
  const SupportCallbackSlot({required this.startsAt, required this.label});
  final DateTime startsAt;
  final String label;
}

class SupportCallbackSlots {
  const SupportCallbackSlots({
    this.timezone,
    this.slots = const [],
    this.queuePosition,
  });
  factory SupportCallbackSlots.fromJson(Map<String, dynamic> value) =>
      SupportCallbackSlots(
        timezone: _text(value['timezone']),
        queuePosition: _optionalInt(value['queue_position']),
        slots: List.unmodifiable([
          for (final item
              in (value['slots'] is List ? value['slots'] as List : []))
            if (item is Map &&
                _date(item['starts_at']) != null &&
                _text(item['label']) != null)
              SupportCallbackSlot(
                startsAt: _date(item['starts_at'])!,
                label: _text(item['label'])!,
              ),
        ]),
      );
  final String? timezone;
  final List<SupportCallbackSlot> slots;
  final int? queuePosition;
}

class SupportCallJoin {
  const SupportCallJoin(this.call, this.media);
  factory SupportCallJoin.fromJson(Map<String, dynamic> value) {
    final media = _map(value['media']);
    return SupportCallJoin(
      SupportCall.fromJson(_map(value['call'])),
      SupportMediaJoin(
        provider: _text(media['provider']) ?? '',
        expiresAt: _text(media['expires_at']) ?? '',
        payload: media['payload'],
      ),
    );
  }
  final SupportCall call;
  final SupportMediaJoin media;
}

sealed class SupportCallLiveEvent {
  const SupportCallLiveEvent();
}

class SupportCallTranscriptEvent extends SupportCallLiveEvent {
  const SupportCallTranscriptEvent(this.segment);
  final SupportCallSegment segment;
}

class SupportCallSilenceEvent extends SupportCallLiveEvent {
  const SupportCallSilenceEvent(this.secondsLeft);
  final int secondsLeft;
}

class SupportCallStreamReconnect extends SupportCallLiveEvent {
  const SupportCallStreamReconnect();
}

int? supportRetryAfter(SupportRequestException error) =>
    _optionalInt(error.details['retry_after_seconds']);
String? supportErrorReason(SupportRequestException error) =>
    _text(error.details['reason']);
String? supportErrorCallId(SupportRequestException error) =>
    _text(error.details['call_id']);
