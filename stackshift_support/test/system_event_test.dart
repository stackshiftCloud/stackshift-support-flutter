import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/stackshift_support.dart';

void main() {
  test('system events stay optional for older servers', () {
    final joined = SupportMessage.fromJson({
      'id': 'm1',
      'conversation_id': 'c1',
      'sequence': 4,
      'author_type': 'system',
      'body': 'Ada joined the conversation',
      'system_event': 'agent_joined',
      'created_at': '2026-10-12T09:00:00Z',
    });
    expect(joined.systemEvent, 'agent_joined');
    final plain = SupportMessage.fromJson({
      'id': 'm2',
      'conversation_id': 'c1',
      'sequence': 5,
      'author_type': 'staff',
      'body': 'Hello',
      'created_at': '2026-10-12T09:01:00Z',
    });
    expect(plain.systemEvent, isNull);
  });
}
