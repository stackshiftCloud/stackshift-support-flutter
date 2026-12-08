part of 'conversation_controller.dart';

extension _SupportConversationRealtime on SupportConversationController {
  void _syncRealtime() {
    if (!_started || !foreground || _disposed) {
      _subscription?.cancel();
      _subscription = null;
      _filesTimer?.cancel();
      _filesTimer = null;
      return;
    }
    _subscription ??= client.realtime.subscribe(
      onEvent: _onEvent,
      onPoll: _onPoll,
    );
    _watchFiles();
  }

  void _onPoll() {
    unawaited(refresh());
    if (_id == null) unawaited(refreshFiles());
  }

  void _onEvent(SupportEventAction action) {
    if (action.kind == SupportEventKind.resync) {
      _pendingEvents.clear();
      _refreshPending = true;
    } else if (action.conversationId == null || action.conversationId != _id) {
      return;
    } else if (!_pendingEvents.any(
      (queued) =>
          queued.kind == action.kind && queued.redacted == action.redacted,
    )) {
      _pendingEvents.add(action);
    }
    unawaited(_drainEvents());
  }

  Future<void> _drainEvents() async {
    if (_disposed ||
        loading ||
        loadingOlder ||
        !client.isAuthenticated ||
        _id == null)
      return;
    if (_refreshPending) {
      _refreshPending = false;
      _pendingEvents.clear();
      return refresh();
    }
    if (!initialized) _pendingEvents.clear();
    if (_pendingEvents.isEmpty) return;
    final epoch = client.generation;
    loading = true;
    _emit();
    try {
      while (_pendingEvents.isNotEmpty) {
        final action = _pendingEvents.removeAt(0);
        if (action.kind == SupportEventKind.caseUpdated) {
          await refreshCase();
          if (!_current(epoch)) return;
        } else if (action.kind == SupportEventKind.conversation) {
          final detail = await client.conversation(_id!);
          if (!_current(epoch)) return;
          conversation = detail;
        } else if (action.redacted) {
          final page = await client.messagePage(_id!);
          if (!_current(epoch)) return;
          _merge(page.items);
        } else {
          await _newerMessages(epoch);
          if (!_current(epoch)) return;
        }
        _emit();
      }
      loadError = null;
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

  Future<void> _newerMessages(int epoch) async {
    var after = messages.isEmpty ? null : messages.last.sequence;
    for (var pages = 0; pages < 20; pages++) {
      final page = await client.messagePage(_id!, afterSequence: after);
      if (!_current(epoch)) return;
      if (after == null) previousSequence = page.previousSequence;
      _merge(page.items);
      if (after == null || page.nextSequence == null) return;
      after = page.nextSequence;
    }
  }

  void _watchFiles() {
    if (_filesTimer != null || !_started || !foreground || _disposed) return;
    if (draft.attachments.every(
      (file) => ['ready', 'rejected', 'deleted'].contains(file.state),
    ))
      return;
    _filesTimer = Timer(const Duration(seconds: 5), () async {
      await refreshFiles();
      _filesTimer = null;
      _watchFiles();
    });
  }
}
