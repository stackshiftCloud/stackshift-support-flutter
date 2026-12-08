import 'dart:convert';

class SupportEventFrame {
  const SupportEventFrame({this.id, this.event, this.data = ''});
  final String? id, event;
  final String data;
}

class SupportEventParser {
  String _buffer = '';
  String? _id, _event;
  final _data = <String>[];
  bool _hasField = false;

  List<SupportEventFrame> add(String chunk) {
    _buffer += chunk;
    final frames = <SupportEventFrame>[];
    var newline = _buffer.indexOf('\n');
    while (newline >= 0) {
      var line = _buffer.substring(0, newline);
      _buffer = _buffer.substring(newline + 1);
      if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
      final frame = _line(line);
      if (frame != null) frames.add(frame);
      newline = _buffer.indexOf('\n');
    }
    return frames;
  }

  SupportEventFrame? _line(String line) {
    if (line.isEmpty) return _dispatch();
    if (line.startsWith(':')) return null;
    final colon = line.indexOf(':');
    final field = colon < 0 ? line : line.substring(0, colon);
    var value = colon < 0 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (field) {
      case 'id':
        _id = value;
      case 'event':
        _event = value;
      case 'data':
        _data.add(value);
      default:
        return null;
    }
    _hasField = true;
    return null;
  }

  SupportEventFrame? _dispatch() {
    final frame = _hasField
        ? SupportEventFrame(id: _id, event: _event, data: _data.join('\n'))
        : null;
    _id = null;
    _event = null;
    _data.clear();
    _hasField = false;
    return frame;
  }
}

enum SupportEventKind {
  cursor,
  reconnect,
  resync,
  revoked,
  messages,
  conversation,
  caseUpdated,
  tickets,
  call,
  callback,
  ignored,
}

class SupportEventAction {
  const SupportEventAction(
    this.kind, {
    this.cursor,
    this.conversationId,
    this.redacted = false,
    this.eventType,
    this.payload = const {},
  });
  final SupportEventKind kind;
  final String? cursor, conversationId, eventType;
  final bool redacted;
  final Map<String, dynamic> payload;
  bool get changesConversationList => const {
    SupportEventKind.messages,
    SupportEventKind.conversation,
    SupportEventKind.resync,
  }.contains(kind);
}

SupportEventAction classifySupportEvent(SupportEventFrame frame) {
  switch (frame.event) {
    case 'ready' || 'watermark':
      return SupportEventAction(SupportEventKind.cursor, cursor: frame.id);
    case 'reconnect':
      return const SupportEventAction(SupportEventKind.reconnect);
    case 'resync_required':
      return const SupportEventAction(SupportEventKind.resync);
    case 'access_revoked':
      return const SupportEventAction(SupportEventKind.revoked);
  }
  final ignored = SupportEventAction(
    SupportEventKind.ignored,
    cursor: frame.id,
  );
  final Map<String, dynamic> value;
  try {
    value = jsonDecode(frame.data) as Map<String, dynamic>;
  } catch (_) {
    return ignored;
  }
  final type = value['event_type'] is String
      ? value['event_type'] as String
      : frame.event ?? '';
  final payload = value['payload'] is Map ? value['payload'] as Map : const {};
  final resourceId = value['resource_id'];
  switch (value['resource_type']) {
    case 'message':
      final conversationId = payload['conversation_id'];
      return conversationId is String && conversationId.isNotEmpty
          ? SupportEventAction(
              SupportEventKind.messages,
              cursor: frame.id,
              conversationId: conversationId,
              redacted: type == 'message.redacted',
            )
          : ignored;
    case 'case':
      final conversationId = payload['conversation_id'];
      return conversationId is String && conversationId.isNotEmpty
          ? SupportEventAction(
              SupportEventKind.caseUpdated,
              cursor: frame.id,
              conversationId: conversationId,
            )
          : ignored;
    case 'conversation':
      return resourceId is String && resourceId.isNotEmpty
          ? SupportEventAction(
              SupportEventKind.conversation,
              cursor: frame.id,
              conversationId: resourceId,
            )
          : ignored;
    case 'call' || 'callback':
      return SupportEventAction(
        value['resource_type'] == 'call'
            ? SupportEventKind.call
            : SupportEventKind.callback,
        cursor: frame.id,
        eventType: type,
        payload: Map<String, dynamic>.from(payload),
      );
    case 'ticket' || 'ticket_update':
      return SupportEventAction(SupportEventKind.tickets, cursor: frame.id);
  }
  return type.startsWith('ticket.')
      ? SupportEventAction(SupportEventKind.tickets, cursor: frame.id)
      : ignored;
}
