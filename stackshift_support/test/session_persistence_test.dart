import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';

const key = 'stackshift.support.session:https://api.example.test:pk';
final future = DateTime.now().toUtc().add(const Duration(days: 30));

class ThrowingStorage implements SupportSessionStorage {
  @override
  Future<String?> read(String key) => throw StateError('no keychain');
  @override
  Future<void> write(String key, String value) async =>
      throw StateError('no keychain');
  @override
  Future<void> delete(String key) => throw StateError('no keychain');
}

Map<String, dynamic> sessionJson(String name) => {
  'session_id': 'sid-$name',
  'access_token': 'access-$name',
  'refresh_token': 'refresh-$name',
  'access_expires_at': future.toIso8601String(),
  'refresh_expires_at': future.toIso8601String(),
  'absolute_expires_at': future.toIso8601String(),
};

String assertion(String subject) =>
    'header.${base64Url.encode(utf8.encode(jsonEncode({'sub': subject}))).replaceAll('=', '')}.signature';

StackshiftSupportClient persistedClient(
  SupportSessionStorage storage,
  Future<http.Response> Function(http.Request) handler,
) => StackshiftSupportClient(
  apiOrigin: Uri.parse('https://api.example.test'),
  publishableKey: 'pk',
  httpClient: MockClient(handler),
  sessionStorage: storage,
);

Map<String, dynamic> stored(SupportMemorySessionStorage storage) =>
    jsonDecode(storage.values[key]!) as Map<String, dynamic>;

void main() {
  test('anonymous start persists and is restored without network', () async {
    final storage = SupportMemorySessionStorage();
    var starts = 0;
    final first = persistedClient(storage, (request) async {
      starts++;
      return jsonResponse(sessionJson('one'));
    });
    await first.startAnonymous();
    expect(stored(storage), {
      ...sessionJson('one')..remove('refresh_expires_at'),
      'identified': false,
      'subject': null,
    });
    first.dispose();
    expect(storage.values, contains(key));
    final second = persistedClient(
      storage,
      (_) async => fail('restored sessions need no network'),
    );
    final session = await second.startAnonymous();
    expect(session.accessToken, 'access-one');
    expect(second.isAuthenticated, isTrue);
    expect(starts, 1);
    second.dispose();
  });

  test('expired or malformed stored sessions are deleted', () async {
    final storage = SupportMemorySessionStorage();
    storage.values[key] = jsonEncode({
      ...sessionJson('old'),
      'absolute_expires_at': '2020-01-01T00:00:00Z',
    });
    final client = persistedClient(
      storage,
      (_) async => jsonResponse(sessionJson('new')),
    );
    expect(await client.restoreStoredSession(), isNull);
    expect(storage.values, isNot(contains(key)));
    storage.values[key] = '{not json';
    expect(await client.restoreStoredSession(), isNull);
    expect(storage.values, isNot(contains(key)));
    await client.startAnonymous();
    expect(stored(storage)['refresh_token'], 'refresh-new');
    client.dispose();
  });

  test('nanosecond expiries from the server are accepted', () async {
    final storage = SupportMemorySessionStorage();
    storage.values[key] = jsonEncode({
      ...sessionJson('nano'),
      'absolute_expires_at': '${future.year + 1}-10-19T12:00:00.123456789Z',
    });
    final client = persistedClient(storage, (_) async => fail('no network'));
    expect((await client.restoreStoredSession())?.accessToken, 'access-nano');
    expect(client.isAuthenticated, isTrue);
    client.dispose();
  });

  test('rotation is stored before use and refresh is single-flight', () async {
    final storage = SupportMemorySessionStorage();
    var refreshes = 0;
    final client = persistedClient(storage, (request) async {
      if (request.url.path.endsWith('/sessions/anonymous')) {
        return jsonResponse(sessionJson('one'));
      }
      if (request.url.path.endsWith('/sessions/refresh')) {
        refreshes++;
        expect(jsonDecode(request.body)['refresh_token'], 'refresh-one');
        return jsonResponse({...sessionJson('two'), 'session_id': null});
      }
      if (request.headers['Authorization'] == 'Bearer access-one') {
        return jsonResponse({}, 401);
      }
      expect(stored(storage)['refresh_token'], 'refresh-two');
      return jsonResponse({'items': []});
    });
    await client.startAnonymous();
    await Future.wait([client.conversations(), client.refresh()]);
    expect(refreshes, 1);
    expect(stored(storage)['session_id'], 'sid-one');
    expect(stored(storage)['access_token'], 'access-two');
    expect(client.currentSession!.sessionId, 'sid-one');
    client.dispose();
  });

  test('rejected refresh, logout and destroy clear storage', () async {
    final storage = SupportMemorySessionStorage();
    final client = persistedClient(storage, (request) async {
      if (request.url.path.endsWith('/sessions/anonymous')) {
        return jsonResponse(sessionJson('one'));
      }
      if (request.url.path.endsWith('/logout')) return jsonResponse({});
      return jsonResponse({}, 401);
    });
    await client.startAnonymous();
    await expectLater(
      client.refresh(),
      throwsA(isA<SupportRequestException>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(storage.values, isEmpty);
    await client.startAnonymous();
    await client.logout();
    expect(storage.values, isEmpty);
    await client.startAnonymous();
    client.destroy();
    await Future<void>.delayed(Duration.zero);
    expect(storage.values, isEmpty);
    client.dispose();
  });

  test('identify reuses only the same subject', () async {
    final storage = SupportMemorySessionStorage();
    final assertions = <String>[];
    final client = persistedClient(storage, (request) async {
      final value = jsonDecode(request.body)['assertion'] as String? ?? '';
      assertions.add(value);
      return jsonResponse(sessionJson('id${assertions.length}'));
    });
    await client.identify(assertion('user-1'));
    expect(stored(storage)['identified'], isTrue);
    expect(stored(storage)['subject'], 'user-1');
    final again = await client.identify(assertion('user-1'));
    expect(again.accessToken, 'access-id1');
    expect(assertions, hasLength(1));
    final other = await client.identify(assertion('user-2'));
    expect(other.accessToken, 'access-id2');
    expect(stored(storage)['subject'], 'user-2');
    await client.startAnonymous();
    expect(assertions, hasLength(3));
    expect(stored(storage)['identified'], isFalse);
    await client.identify('not-a-jwt');
    await client.identify('not-a-jwt');
    expect(assertions, hasLength(5));
    client.dispose();
  });

  test('host-managed sessions are never persisted', () async {
    final storage = SupportMemorySessionStorage();
    storage.values[key] = jsonEncode(sessionJson('sdk'));
    final client = persistedClient(
      storage,
      (_) async => jsonResponse(sessionJson('rotated')),
    );
    client.restore(const SupportSession('host', 'host-refresh'));
    await client.refresh();
    expect(client.currentSession!.accessToken, 'access-rotated');
    expect(storage.values, isEmpty);
    client.dispose();
  });

  test('storage failures never break start or refresh', () async {
    final client = persistedClient(
      ThrowingStorage(),
      (_) async => jsonResponse(sessionJson('one')),
    );
    expect(await client.restoreStoredSession(), isNull);
    expect((await client.startAnonymous()).accessToken, 'access-one');
    expect((await client.refresh()).accessToken, 'access-one');
    client.logout().ignore();
    client.dispose();
  });
}
