import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'client.dart';
import 'event_stream.dart';

class SupportRealtimeSubscription {
  SupportRealtimeSubscription._(this._owner, this._onEvent, this._onPoll);
  final SupportRealtime _owner;
  final void Function(SupportEventAction action) _onEvent;
  final void Function() _onPoll;
  void cancel() => _owner._remove(this);
}

enum _Outcome { reconnect, resync, revoked, failed }

class SupportRealtime {
  SupportRealtime(
    this.client, {
    this.fallbackInterval = const Duration(seconds: 30),
    this.backoffBase = const Duration(seconds: 1),
    this.backoffCap = const Duration(seconds: 30),
    Random? random,
  }) : _random = random ?? Random();
  final StackshiftSupportClient client;
  final Duration fallbackInterval, backoffBase, backoffCap;
  final Random _random;
  final _subscriptions = <SupportRealtimeSubscription>{};
  int _run = 0, _attempt = 0;
  int? _streamGeneration;
  bool _connected = false, _authRetried = false, _idle = false;
  bool _closed = false, _listening = false;
  Completer<void>? _abort, _wake;
  Timer? _pauseTimer, _fallback;
  bool get connected => _connected;

  SupportRealtimeSubscription subscribe({
    required void Function(SupportEventAction action) onEvent,
    required void Function() onPoll,
  }) {
    final subscription = SupportRealtimeSubscription._(this, onEvent, onPoll);
    if (_closed) return subscription;
    _subscriptions.add(subscription);
    if (_subscriptions.length == 1) _start();
    return subscription;
  }

  void close() {
    _closed = true;
    _subscriptions.clear();
    _stop();
  }

  void _remove(SupportRealtimeSubscription subscription) {
    if (_subscriptions.remove(subscription) && _subscriptions.isEmpty) _stop();
  }

  void _start() {
    final run = ++_run;
    _attempt = 0;
    _authRetried = false;
    if (!_listening) client.addListener(_clientChanged);
    _listening = true;
    unawaited(_loop(run));
  }

  void _stop() {
    _run++;
    if (_listening) client.removeListener(_clientChanged);
    _listening = false;
    _abortStream();
    _resume();
    _setConnected(false, poll: false);
  }

  void _clientChanged() {
    if (_streamGeneration != null && _streamGeneration != client.generation) {
      _abortStream();
    }
    if (_idle && client.isAuthenticated) _resume();
  }

  void _abortStream() {
    final abort = _abort;
    if (abort != null && !abort.isCompleted) abort.complete();
  }

  void _resume() {
    _pauseTimer?.cancel();
    _pauseTimer = null;
    final wake = _wake;
    if (wake != null && !wake.isCompleted) wake.complete();
  }

  Future<void> _pause(Duration? delay) {
    final wake = _wake = Completer<void>();
    if (delay != null) _pauseTimer = Timer(delay, _resume);
    return wake.future;
  }

  void _setConnected(bool value, {required bool poll}) {
    _connected = value;
    if (value || !poll) {
      _fallback?.cancel();
      _fallback = null;
    } else {
      _fallback ??= Timer.periodic(fallbackInterval, (_) {
        for (final subscription in _subscriptions.toList()) {
          subscription._onPoll();
        }
      });
    }
  }

  Duration _backoff() {
    final base = backoffBase * pow(2, min(_attempt++, 16)).toInt();
    final capped = base > backoffCap ? backoffCap : base;
    return capped * (0.5 + _random.nextDouble() * 0.5);
  }

  Future<void> _loop(int run) async {
    while (run == _run) {
      if (!client.isAuthenticated) {
        _idle = true;
        _setConnected(false, poll: false);
        await _pause(null);
        if (run != _run) return;
        _idle = false;
        continue;
      }
      final outcome = await _connect(run);
      if (run != _run) return;
      switch (outcome) {
        case _Outcome.reconnect:
          _setConnected(false, poll: false);
        case _Outcome.resync:
          _setConnected(false, poll: false);
          client.eventCursor = null;
          _dispatch(const SupportEventAction(SupportEventKind.resync));
          client.ticketsChanged.value++;
        case _Outcome.revoked:
          _setConnected(false, poll: true);
          if (_authRetried) await _pause(_backoff());
          if (run != _run) return;
          _authRetried = true;
          try {
            await client.refresh();
          } catch (_) {}
        case _Outcome.failed:
          _setConnected(false, poll: true);
          await _pause(_backoff());
      }
    }
  }

  Future<_Outcome> _connect(int run) async {
    final token = client.currentSession!.accessToken;
    final generation = _streamGeneration = client.generation;
    final abort = _abort = Completer<void>();
    final cursor = client.eventCursor;
    final request = http.AbortableRequest(
      'GET',
      client.apiOrigin.resolve('/support/native/v1/events'),
      abortTrigger: abort.future,
    )..followRedirects = false;
    request.headers.addAll({
      'Authorization': 'Bearer $token',
      'Accept': 'text/event-stream',
      'Cache-Control': 'no-cache',
      if (cursor != null) 'Last-Event-ID': cursor,
    });
    try {
      final sent = client.sendStreaming(request);
      final response = await Future.any<http.StreamedResponse?>([
        sent,
        abort.future.then((_) => null),
      ]);
      if (response == null) {
        unawaited(sent.then((late) => late.stream.listen(null).cancel()));
        return _Outcome.reconnect;
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        unawaited(response.stream.listen(null).cancel());
        return _Outcome.revoked;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        unawaited(response.stream.listen(null).cancel());
        return _Outcome.failed;
      }
      if (run != _run || client.generation != generation) {
        unawaited(response.stream.listen(null).cancel());
        return _Outcome.reconnect;
      }
      _attempt = 0;
      _authRetried = false;
      _setConnected(true, poll: false);
      return await _read(response, abort, generation);
    } catch (_) {
      return _Outcome.failed;
    } finally {
      if (!abort.isCompleted) abort.complete();
      if (identical(_abort, abort)) {
        _abort = null;
        _streamGeneration = null;
      }
    }
  }

  Future<_Outcome> _read(
    http.StreamedResponse response,
    Completer<void> abort,
    int generation,
  ) async {
    final parser = SupportEventParser();
    final done = Completer<_Outcome>();
    void finish(_Outcome outcome) {
      if (!done.isCompleted) done.complete(outcome);
    }

    final subscription = response.stream
        .transform(utf8.decoder)
        .listen(
          (chunk) {
            for (final frame in parser.add(chunk)) {
              if (done.isCompleted) return;
              if (client.generation != generation) {
                finish(_Outcome.reconnect);
                return;
              }
              final outcome = _handle(classifySupportEvent(frame));
              if (outcome != null) finish(outcome);
            }
          },
          onError: (Object _) => finish(_Outcome.failed),
          onDone: () => finish(_Outcome.failed),
          cancelOnError: true,
        );
    unawaited(abort.future.then((_) => finish(_Outcome.reconnect)));
    final outcome = await done.future;
    unawaited(subscription.cancel());
    return outcome;
  }

  _Outcome? _handle(SupportEventAction action) {
    if (action.cursor != null) client.eventCursor = action.cursor;
    switch (action.kind) {
      case SupportEventKind.reconnect:
        return _Outcome.reconnect;
      case SupportEventKind.resync:
        return _Outcome.resync;
      case SupportEventKind.revoked:
        return _Outcome.revoked;
      case SupportEventKind.tickets:
        client.ticketsChanged.value++;
      case SupportEventKind.messages ||
          SupportEventKind.conversation ||
          SupportEventKind.caseUpdated ||
          SupportEventKind.call ||
          SupportEventKind.callback:
        _dispatch(action);
      case SupportEventKind.cursor || SupportEventKind.ignored:
        break;
    }
    return null;
  }

  void _dispatch(SupportEventAction action) {
    for (final subscription in _subscriptions.toList()) {
      subscription._onEvent(action);
    }
  }
}
