import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/stackshift_support.dart';
import 'stream_fixture.dart';

StackshiftSupportClient linkClient([String scheme = 'acme-help']) =>
    StackshiftSupportClient(
      apiOrigin: Uri.parse('https://api.example.com'),
      publishableKey: 'pk',
      sessionStorage: SupportMemorySessionStorage(),
      deepLinkScheme: scheme,
    );

void main() {
  test('custom and legacy schemes resolve UUID conversations only', () {
    final client = linkClient();
    expect(
      client.deepLink(roomId).toString(),
      'acme-help://conversation/$roomId',
    );
    expect(client.conversationId(client.deepLink(roomId)), roomId);
    expect(
      client.conversationId(Uri.parse('ACME-HELP://conversation/$roomId')),
      roomId,
    );
    expect(
      client.conversationId(
        Uri.parse('stackshift-support://conversation/$roomId'),
      ),
      roomId,
    );
    for (final link in [
      'other-app://conversation/$roomId',
      'acme-help://conversation/not-a-uuid',
      'acme-help://ticket/$roomId',
      'acme-help://conversation/$roomId?x=1',
      'acme-help://conversation/$roomId/extra',
    ]) {
      expect(client.conversationId(Uri.parse(link)), isNull, reason: link);
    }
    client.dispose();
  });

  test('push data prefers conversation_id and falls back to deep_link', () {
    final client = linkClient();
    expect(client.conversationIdFromPush({'conversation_id': roomId}), roomId);
    expect(
      client.conversationIdFromPush({
        'conversation_id': 'bad',
        'deep_link': 'acme-help://conversation/$otherRoomId',
      }),
      otherRoomId,
    );
    expect(
      client.conversationIdFromPush({
        'deep_link': 'other-app://conversation/$roomId',
      }),
      isNull,
    );
    expect(client.handlePush({'conversation_id': 'not-a-uuid'}), isFalse);
    expect(client.requestedConversationId, isNull);
    final version = client.navigationVersion;
    expect(client.handlePush({'conversation_id': roomId}), isTrue);
    expect(client.requestedConversationId, roomId);
    expect(client.navigationVersion, version + 1);
    client.dispose();
  });
}
