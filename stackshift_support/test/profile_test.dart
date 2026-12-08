import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'fixture.dart';

void main() {
  test('visitors read and set their own unverified profile', () async {
    final writes = <Map<String, dynamic>>[];
    final client = testClient((request) async {
      expect(request.url.path, '/support/native/v1/profile');
      if (request.method == 'PUT') {
        writes.add(jsonDecode(request.body) as Map<String, dynamic>);
        return jsonResponse({
          'display_name': 'Amara',
          'email': 'amara@example.test',
          'email_verified': false,
          'identified': false,
        });
      }
      return jsonResponse({
        'display_name': null,
        'email': null,
        'email_verified': false,
        'identified': false,
      });
    });
    expect((await client.profile()).identified, isFalse);
    final saved = await client.setProfile(
      displayName: ' Amara ',
      email: ' amara@example.test ',
    );
    expect(writes, [
      {'display_name': 'Amara', 'email': 'amara@example.test'},
    ]);
    expect(saved.emailVerified, isFalse);
    expect(() => client.setProfile(displayName: ' '), throwsArgumentError);
    client.destroy();
  });
}
