import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stackshift_support/stackshift_support.dart';

void main() {
  test('routes conversation deep links', () {
    final client = StackshiftSupportClient(
      apiOrigin: Uri.parse('https://api.example.com'),
      publishableKey: 'pk',
    );
    const id = '0b7d6c1e-2f43-4a51-9d1c-3e6f8a9b0c11';
    expect(
      client.conversationId(Uri.parse('stackshift-support://conversation/$id')),
      id,
    );
  });

  test('refreshes an expired access token and retries once', () async {
    var conversationRequests = 0;
    final client = StackshiftSupportClient(
      apiOrigin: Uri.parse('https://api.example.com'),
      publishableKey: 'pk',
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/sessions/refresh')) {
          expect(request.body, contains('old-refresh'));
          return http.Response(
            '{"access_token":"new-access","refresh_token":"new-refresh"}',
            200,
          );
        }
        conversationRequests++;
        if (conversationRequests == 1) {
          expect(request.headers['Authorization'], 'Bearer old-access');
          return http.Response('{}', 401);
        }
        expect(request.headers['Authorization'], 'Bearer new-access');
        return http.Response('{"items":[]}', 200);
      }),
    );
    client.restore(const SupportSession('old-access', 'old-refresh'));

    expect(await client.conversations(), isEmpty);
    expect(conversationRequests, 2);
  });
}
