import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';

void main() {
  test(
    'late refresh cannot overwrite restored identity or return private data',
    () async {
      final pending = Completer<http.Response>();
      var refreshes = 0;
      final client = testClient((request) async {
        if (request.url.path.endsWith('refresh')) {
          refreshes++;
          return pending.future;
        }
        if (request.headers['Authorization'] == 'Bearer replacement')
          return jsonResponse({'items': []});
        return jsonResponse({}, 401);
      });
      final request = client.conversations();
      final expectation = expectLater(
        request,
        throwsA(isA<SupportSessionChanged>()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(refreshes, 1);
      client.restore(
        const SupportSession('replacement', 'replacement-refresh'),
      );
      pending.complete(
        jsonResponse({'access_token': 'stale', 'refresh_token': 'stale'}),
      );
      await expectation;
      expect(await client.conversations(), isEmpty);
      client.dispose();
    },
  );
  test('late logout cannot erase a replacement session', () async {
    final pending = Completer<http.Response>();
    final client = testClient((_) => pending.future);
    final logout = client.logout();
    final expectation = expectLater(
      logout,
      throwsA(isA<SupportSessionChanged>()),
    );
    client.restore(const SupportSession('new', 'new-refresh'));
    pending.complete(jsonResponse({}));
    await expectation;
    expect(client.isAuthenticated, isTrue);
    client.dispose();
  });
  test(
    'later identity start wins and anonymous requests never carry old bearer',
    () async {
      final pending = Completer<http.Response>();
      var first = true;
      final client = testClient((request) async {
        expect(request.headers.containsKey('Authorization'), isFalse);
        if (first) {
          first = false;
          return pending.future;
        }
        return jsonResponse({
          'access_token': 'new',
          'refresh_token': 'new-refresh',
        });
      });
      final old = client.startAnonymous();
      final expectation = expectLater(
        old,
        throwsA(isA<SupportSessionChanged>()),
      );
      await Future<void>.delayed(Duration.zero);
      await client.identify('assertion');
      pending.complete(
        jsonResponse({'access_token': 'old', 'refresh_token': 'old-refresh'}),
      );
      await expectation;
      expect(client.isAuthenticated, isTrue);
      client.dispose();
    },
  );
  test('destroy clears private drafts and expired refresh logs out', () async {
    final client = testClient((_) async => jsonResponse({}, 401));
    client.drafts['a'] = SupportDraft()..body = 'private';
    await expectLater(
      client.conversations(),
      throwsA(isA<SupportRequestException>()),
    );
    expect(client.isAuthenticated, isFalse);
    expect(client.drafts, isEmpty);
    client.dispose();
  });
  test('transport bounds requests that do not complete', () async {
    final client = StackshiftSupportClient(
      apiOrigin: Uri.parse('https://api.example.test'),
      publishableKey: 'pk',
      requestTimeout: const Duration(milliseconds: 20),
      httpClient: MockClient((_) => Completer<http.Response>().future),
    );
    client.restore(const SupportSession('a', 'r'));
    await expectLater(client.conversations(), throwsA(isA<TimeoutException>()));
    client.dispose();
  });
  test('rejects remote cleartext origins and credential-bearing URLs', () {
    for (final origin in [
      'http://api.example.test',
      'https://user:pass@api.example.test',
      'https://api.example.test/path',
    ]) {
      expect(
        () => StackshiftSupportClient(
          apiOrigin: Uri.parse(origin),
          publishableKey: 'pk',
        ),
        throwsArgumentError,
      );
    }
  });
}
