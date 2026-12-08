import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:http/http.dart' as http;
import 'models.dart';
import 'session_storage.dart';

class SupportTransport extends ChangeNotifier {
  SupportTransport({
    required this.apiOrigin,
    required this.publishableKey,
    http.Client? httpClient,
    this.requestTimeout = const Duration(seconds: 30),
    SupportSessionStorage? sessionStorage,
  }) : _http = httpClient ?? http.Client(),
       _ownsHttp = httpClient == null,
       sessionStorage = sessionStorage ?? SupportSecureSessionStorage() {
    validateSupportUrl(apiOrigin);
    if (apiOrigin.hasQuery ||
        apiOrigin.hasFragment ||
        (apiOrigin.path.isNotEmpty && apiOrigin.path != '/')) {
      throw ArgumentError('apiOrigin must be an origin');
    }
  }
  final Uri apiOrigin;
  final String publishableKey;
  final Duration requestTimeout;
  final SupportSessionStorage sessionStorage;
  late final _vault = SupportSessionVault(
    sessionStorage,
    supportSessionKey(apiOrigin, publishableKey),
  );
  final http.Client _http;
  final bool _ownsHttp;
  final _requests = <Completer<void>>{};
  final drafts = <String, SupportDraft>{};
  SupportSession? _session;
  Future<SupportSession>? _refreshing;
  int _generation = 0;
  bool _managed = false, _keepStored = false;
  String? eventCursor;
  int get generation => _generation;
  bool get isAuthenticated => _session != null;
  SupportSession? get currentSession => _session;
  void assertGeneration(int expected) {
    if (_generation != expected) throw const SupportSessionChanged();
  }

  void restore(SupportSession session) {
    destroy();
    _session = session;
    notifyListeners();
  }

  void destroy() {
    _generation++;
    _session = null;
    _refreshing = null;
    _managed = false;
    eventCursor = null;
    if (!_keepStored) _vault.forget();
    drafts.clear();
    for (final abort in _requests.toList()) {
      if (!abort.isCompleted) abort.complete();
    }
    notifyListeners();
  }

  void _invalidateKeepingStored() {
    _keepStored = true;
    try {
      destroy();
    } finally {
      _keepStored = false;
    }
  }

  SupportSession _adopt(SupportSession session) {
    _session = session;
    _managed = true;
    notifyListeners();
    return session;
  }

  Future<SupportSession?> restoreStoredSession() async {
    final epoch = generation;
    final stored = await _vault.load();
    assertGeneration(epoch);
    if (stored == null) return null;
    _invalidateKeepingStored();
    return _adopt(stored);
  }

  void refreshConversations() => notifyListeners();
  Future<SupportSession> startAnonymous() =>
      _start('anonymous', const {}, (stored) => !stored.identified);
  Future<SupportSession> identify(String assertion) {
    final subject = supportAssertionSubject(assertion);
    return _start(
      'identified',
      {'assertion': assertion},
      (stored) =>
          subject != null && stored.identified && stored.subject == subject,
      subject: subject,
    );
  }

  Future<SupportSession> _start(
    String kind,
    Map<String, dynamic> values,
    bool Function(SupportSession stored) reusable, {
    String? subject,
  }) async {
    _invalidateKeepingStored();
    final epoch = generation;
    final stored = await _vault.load();
    assertGeneration(epoch);
    if (stored != null && reusable(stored)) return _adopt(stored);
    _vault.forget();
    final timezone = await supportDeviceTimezone();
    assertGeneration(epoch);
    final value = await request(
      'POST',
      '/sessions/$kind',
      body: {
        ...values,
        'publishable_key': publishableKey,
        'timezone': ?timezone,
      },
      authenticated: false,
    );
    assertGeneration(epoch);
    final session = SupportSession.fromJson(
      value,
      identified: kind == 'identified',
      subject: subject,
    );
    await _vault.save(session, when: () => generation == epoch);
    assertGeneration(epoch);
    return _adopt(session);
  }

  Future<void> logout() async {
    final token = _session?.accessToken;
    destroy();
    if (token == null) return;
    final epoch = generation;
    final abort = Completer<void>();
    final req = http.AbortableRequest(
      'POST',
      apiOrigin.resolve('/support/native/v1/sessions/logout'),
      abortTrigger: abort.future,
    )..followRedirects = false;
    req.headers.addAll({
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    });
    req.body = '{}';
    final response = await sendRaw(req, abort, epoch);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SupportRequestException(response.statusCode);
    }
  }

  Future<SupportSession> refresh() {
    final current = _session;
    if (current == null)
      return Future.error(const SupportRequestException(401));
    if (_refreshing != null) return _refreshing!;
    final epoch = generation, managed = _managed;
    late final Future<SupportSession> operation;
    operation = (() async {
      try {
        final timezone = await supportDeviceTimezone();
        assertGeneration(epoch);
        final value = await request(
          'POST',
          '/sessions/refresh',
          body: {
            'refresh_token': current.refreshToken,
            'timezone': ?timezone,
          },
          authenticated: false,
        );
        assertGeneration(epoch);
        final rotated = current.rotated(value);
        if (managed) {
          await _vault.save(rotated, when: () => generation == epoch);
          assertGeneration(epoch);
        }
        _session = rotated;
        notifyListeners();
        return rotated;
      } on SupportRequestException catch (error) {
        if (epoch == generation && [400, 401, 403].contains(error.statusCode))
          destroy();
        rethrow;
      } finally {
        if (identical(_refreshing, operation)) _refreshing = null;
      }
    })();
    return _refreshing = operation;
  }

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
    bool authenticated = true,
    Future<void>? cancellation,
    int? revision,
  }) async {
    final response = await responseFor(
      method,
      path,
      body: body,
      idempotencyKey: idempotencyKey,
      authenticated: authenticated,
      cancellation: cancellation,
      revision: revision,
    );
    return response.body.isEmpty
        ? {}
        : jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<http.Response> responseFor(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
    bool authenticated = true,
    Future<void>? cancellation,
    int? revision,
  }) async {
    final epoch = generation;
    for (var attempt = 0; attempt < 2; attempt++) {
      assertGeneration(epoch);
      final token = authenticated ? _session?.accessToken : null;
      if (authenticated && token == null)
        throw const SupportRequestException(401);
      final abort = Completer<void>();
      cancellation?.then((_) {
        if (!abort.isCompleted) abort.complete();
      });
      final req = http.AbortableRequest(
        method,
        apiOrigin.resolve('/support/native/v1$path'),
        abortTrigger: abort.future,
      )..followRedirects = false;
      req.headers.addAll({
        'Accept': 'application/json',
        if (body != null) 'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
        if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
        if (revision != null) 'If-Match': '$revision',
      });
      if (body != null) req.body = jsonEncode(body);
      final response = await sendRaw(req, abort, epoch);
      if (response.statusCode == 401 && authenticated && attempt == 0) {
        if (_session?.accessToken == token) await refresh();
        continue;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String code = 'request_failed';
        var details = const <String, dynamic>{};
        try {
          final error = (jsonDecode(response.body) as Map)['error'] as Map?;
          code = error?['code'] as String? ?? code;
          if (error?['details'] is Map) {
            details = Map<String, dynamic>.from(error!['details'] as Map);
          }
        } catch (_) {}
        if (authenticated && response.statusCode == 401 && generation == epoch)
          destroy();
        throw SupportRequestException(response.statusCode, code, details);
      }
      return response;
    }
    throw const SupportRequestException(401);
  }

  Future<http.Response> sendRaw(
    http.BaseRequest req,
    Completer<void> abort,
    int epoch,
  ) async {
    assertGeneration(epoch);
    _requests.add(abort);
    final timer = Timer(requestTimeout, () {
      if (!abort.isCompleted) abort.complete();
    });
    try {
      final response = await _http
          .send(req)
          .then(http.Response.fromStream)
          .timeout(requestTimeout);
      assertGeneration(epoch);
      if (abort.isCompleted)
        throw const SupportRequestException(0, 'request_cancelled');
      return response;
    } finally {
      timer.cancel();
      _requests.remove(abort);
    }
  }

  Future<http.StreamedResponse> sendStreaming(http.BaseRequest request) =>
      _http.send(request);

  @override
  void dispose() {
    _invalidateKeepingStored();
    if (_ownsHttp) _http.close();
    super.dispose();
  }
}

void validateSupportUrl(Uri uri) {
  final local =
      uri.scheme == 'http' &&
      ['localhost', '127.0.0.1', '::1'].contains(uri.host);
  if (uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      (uri.scheme != 'https' && !local)) {
    throw ArgumentError('HTTPS is required outside loopback development');
  }
}

String? _deviceTimezone;

Future<String?> supportDeviceTimezone() async {
  if (_deviceTimezone != null) return _deviceTimezone;
  try {
    final identifier = (await FlutterTimezone.getLocalTimezone()).identifier;
    return _deviceTimezone = identifier.isEmpty ? null : identifier;
  } catch (_) {
    return null;
  }
}
