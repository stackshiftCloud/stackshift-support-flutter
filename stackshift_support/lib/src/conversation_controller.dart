import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'client.dart';
import 'models.dart';
import 'cases.dart';
import 'event_stream.dart';
import 'realtime.dart';
part 'case_controller.dart';
part 'conversation_realtime.dart';

class SupportConversationController extends ChangeNotifier {
  SupportConversationController(this.client, String? conversationId)
    : _id = conversationId,
      _epoch = client.generation {
    client.addListener(_sessionChanged);
  }
  final StackshiftSupportClient client;
  String? _id;
  String? get conversationId => _id;
  int _epoch;
  bool _disposed = false, _reading = false;
  bool loading = false, loadingOlder = false, foreground = true;
  bool initialized = false;
  Object? loadError, readError;
  SupportConversation? conversation;
  SupportCaseResponse? caseStatus;
  bool caseLoading = false, caseError = false, caseConfirmed = false;
  String? casePending;
  int _caseRevision = 0;
  List<SupportMessage> messages = [];
  int? previousSequence;
  int _readSequence = 0;
  DateTime? _readRetryAt;
  Timer? _filesTimer;
  SupportRealtimeSubscription? _subscription;
  bool _started = false, _refreshPending = false;
  final _pendingEvents = <SupportEventAction>[];
  SupportDraft get draft =>
      client.drafts.putIfAbsent(_id ?? 'new', SupportDraft.new);
  bool get unavailable =>
      loadError is SupportRequestException &&
      [403, 404].contains((loadError as SupportRequestException).statusCode);
  bool get canSend =>
      client.isAuthenticated &&
      !unavailable &&
      (conversation?.canReply ?? _id == null);
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  bool _current(int epoch) => !_disposed && epoch == client.generation;
  void start() {
    _started = true;
    unawaited(refresh());
    _syncRealtime();
  }

  void setForeground(bool active) {
    foreground = active;
    _syncRealtime();
    if (active) unawaited(refresh());
  }

  void _sessionChanged() {
    if (_epoch != client.generation) {
      _epoch = client.generation;
      messages = [];
      conversation = null;
      caseStatus = null;
      caseLoading = caseError = caseConfirmed = false;
      casePending = null;
      _caseRevision++;
      previousSequence = null;
      initialized = false;
      loading = false;
      loadingOlder = false;
      _reading = false;
      _readSequence = 0;
      _readRetryAt = null;
      loadError = null;
      readError = null;
      _pendingEvents.clear();
      _refreshPending = false;
    }
    _emit();
    if (client.isAuthenticated && foreground) unawaited(refresh());
  }

  void setBody(String value) {
    draft.body = value;
    _emit();
  }

  void removeAttachment(String id) {
    draft.attachments = draft.attachments
        .where((file) => file.id != id)
        .toList();
    _emit();
  }

  void addAttachment(SupportAttachment file) {
    draft.attachments = [
      ...draft.attachments.where((item) => item.id != file.id),
      file,
    ];
    _emit();
    _watchFiles();
  }

  Future<void> refresh() async {
    if (_disposed ||
        loading ||
        loadingOlder ||
        !client.isAuthenticated ||
        _id == null)
      return;
    final epoch = client.generation;
    loading = true;
    _emit();
    try {
      final detail = await client.conversation(_id!);
      if (!_current(epoch)) return;
      conversation = detail;
      _emit();
      var page = await client.messagePage(_id!);
      if (!_current(epoch)) return;
      final first = messages.isEmpty ? null : messages.first.sequence;
      final retained = [...page.items];
      while (first != null &&
          retained.isNotEmpty &&
          retained.first.sequence > first &&
          page.previousSequence != null) {
        page = await client.messagePage(
          _id!,
          beforeSequence: page.previousSequence,
        );
        if (!_current(epoch)) return;
        retained.insertAll(0, page.items);
      }
      if (!initialized) previousSequence = page.previousSequence;
      messages = retained
          .where((message) => first == null || message.sequence >= first)
          .toList();
      conversation = detail;
      initialized = true;
      loadError = null;
      await refreshCase();
      if (!_current(epoch)) return;
      for (final file in draft.attachments.toList()) {
        if (!['ready', 'rejected', 'deleted'].contains(file.state)) {
          final status = await client.attachmentStatus(file.id);
          if (!_current(epoch)) return;
          if (draft.attachments.any((value) => value.id == file.id))
            addAttachment(status);
        }
      }
    } catch (error) {
      if (_current(epoch)) loadError = error;
    } finally {
      if (_current(epoch)) {
        loading = false;
        _emit();
        unawaited(_drainEvents());
      }
    }
  }

  Future<void> refreshFiles() async {
    final epoch = client.generation;
    for (final file in draft.attachments.toList()) {
      if (['ready', 'rejected', 'deleted'].contains(file.state)) continue;
      try {
        final status = await client.attachmentStatus(file.id);
        if (!_current(epoch)) return;
        if (draft.attachments.any((value) => value.id == file.id))
          addAttachment(status);
      } catch (error) {
        if (_current(epoch)) {
          loadError = error;
          _emit();
        }
      }
    }
  }

  Future<void> older() async {
    if (_disposed ||
        loading ||
        loadingOlder ||
        previousSequence == null ||
        _id == null)
      return;
    final epoch = client.generation;
    loadingOlder = true;
    _emit();
    try {
      final page = await client.messagePage(
        _id!,
        beforeSequence: previousSequence,
      );
      if (!_current(epoch)) return;
      previousSequence = page.previousSequence;
      _merge(page.items);
      loadError = null;
    } catch (error) {
      if (_current(epoch)) loadError = error;
    } finally {
      if (_current(epoch)) {
        loadingOlder = false;
        _emit();
        unawaited(_drainEvents());
      }
    }
  }

  void _merge(List<SupportMessage> values) {
    final byId = {
      for (final value in messages) value.id: value,
      for (final value in values) value.id: value,
    };
    messages = byId.values.toList()
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
  }

  Future<void> markVisibleRead() async {
    if ((_readRetryAt?.isAfter(DateTime.now()) ?? false) ||
        !foreground ||
        _reading ||
        _id == null ||
        messages.isEmpty ||
        !client.isAuthenticated)
      return;
    final sequence = messages.last.sequence;
    if (sequence <= _readSequence) return;
    final epoch = client.generation;
    _reading = true;
    try {
      await client.markRead(_id!, sequence);
      if (_current(epoch)) {
        _readSequence = sequence;
        readError = null;
        _readRetryAt = null;
      }
    } catch (error) {
      if (_current(epoch)) {
        readError = error;
        _readRetryAt = DateTime.now().add(const Duration(seconds: 5));
      }
    } finally {
      if (_current(epoch)) {
        _reading = false;
        _emit();
      }
    }
  }

  Future<String?> send() async {
    final current = draft;
    if (current.sending || !canSend) return null;
    if (current.intent == null) {
      if ((current.body.trim().isEmpty && current.attachments.isEmpty) ||
          utf8.encode(current.body).length > 16384 ||
          current.attachments.length > 5 ||
          current.attachments.any((file) => !file.ready))
        return null;
      current.intent = SupportSendIntent(
        current.body,
        current.attachments.map((file) => file.id),
      );
    }
    final intent = current.intent!;
    final epoch = client.generation;
    current.sending = true;
    current.sendError = null;
    _emit();
    try {
      if (_id == null) {
        final result = await client.createConversation(
          intent.body,
          intent.key,
          attachmentIds: intent.attachmentIds,
        );
        client.assertGeneration(epoch);
        final created = SupportConversation.fromJson(
          result['conversation'] as Map<String, dynamic>,
        );
        _id = created.id;
        client.drafts.remove('new');
        client.drafts[_id!] = current;
        if (!_disposed) conversation = created;
        final message = SupportMessage.fromJson(
          result['message'] as Map<String, dynamic>,
        );
        if (!_disposed) _merge([message]);
      } else {
        final message = await client.send(
          _id!,
          intent.body,
          intent.key,
          attachmentIds: intent.attachmentIds,
        );
        client.assertGeneration(epoch);
        if (!_disposed) _merge([message]);
      }
      if (current.body == intent.body) current.body = '';
      current.attachments.removeWhere(
        (file) => intent.attachmentIds.contains(file.id),
      );
      current.intent = null;
      unawaited(refresh());
      return _id;
    } catch (error) {
      if (epoch == client.generation) {
        current.sendError = error;
        if (error is SupportRequestException && error.definitive)
          current.intent = null;
      }
      return null;
    } finally {
      if (epoch == client.generation) {
        current.sending = false;
        _emit();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _filesTimer?.cancel();
    _subscription?.cancel();
    client.removeListener(_sessionChanged);
    super.dispose();
  }
}
