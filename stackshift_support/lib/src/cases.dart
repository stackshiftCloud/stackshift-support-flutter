import 'client.dart';

class SupportCaseQuestion {
  SupportCaseQuestion(Map<String, dynamic> json)
    : fact = json['fact'] as String,
      prompt = Map<String, String>.from(json['prompt'] as Map);
  final String fact;
  final Map<String, String> prompt;
}

class SupportCase {
  SupportCase(Map<String, dynamic> json)
    : id = json['id'] as String,
      conversationId = json['conversation_id'] as String,
      state = json['state'] as String,
      engineeringStatus =
          [
            "preparing",
            "engineering",
            "waiting_deployment",
            "verified",
            "failed",
            "cancelled",
          ].contains(json['engineering_status'])
          ? json['engineering_status'] as String
          : null,
      revision = json['revision'] as int,
      deadlineAt = DateTime.parse(json['deadline_at'] as String),
      questions = (json['questions'] as List)
          .map((q) => SupportCaseQuestion(Map<String, dynamic>.from(q as Map)))
          .toList();
  final String id, conversationId, state;
  final String? engineeringStatus;
  final int revision;
  final DateTime deadlineAt;
  final List<SupportCaseQuestion> questions;
}

class SupportCaseConfirmation {
  SupportCaseConfirmation(Map<String, dynamic> json)
    : receiptId = json['receipt_id'] as String,
      revision = json['revision'] as int,
      operation = json['operation'] as String,
      expiresAt = DateTime.parse(json['expires_at'] as String),
      arguments = Map<String, Object>.from(json['arguments'] as Map) {
    if (revision < 1 ||
        arguments.values.any((v) => v is! String && v is! num && v is! bool)) {
      throw const FormatException('Invalid confirmation');
    }
  }
  final String receiptId, operation;
  final int revision;
  final DateTime expiresAt;
  final Map<String, Object> arguments;
  bool get expired => !expiresAt.isAfter(DateTime.now());
}

class SupportCaseResponse {
  SupportCaseResponse(Map<String, dynamic> json)
    : currentCase = json['case'] == null
          ? null
          : SupportCase(Map<String, dynamic>.from(json['case'] as Map)),
      confirmations = (json['confirmations'] as List)
          .map(
            (r) => SupportCaseConfirmation(Map<String, dynamic>.from(r as Map)),
          )
          .toList();
  final SupportCase? currentCase;
  final List<SupportCaseConfirmation> confirmations;
}

extension SupportCases on StackshiftSupportClient {
  Future<SupportCaseResponse> caseStatus(String conversationId) async {
    final result = SupportCaseResponse(
      await request(
        'GET',
        '/conversations/${Uri.encodeComponent(conversationId)}/case',
      ),
    );
    if ((result.currentCase != null &&
            result.currentCase!.conversationId != conversationId) ||
        (result.currentCase == null && result.confirmations.isNotEmpty)) {
      throw const FormatException('Invalid case scope');
    }
    return result;
  }

  Future<void> confirmCaseAction(
    String conversationId,
    String receiptId,
    int revision,
  ) async {
    if (revision < 1) throw const FormatException('Invalid revision');
    await request(
      'POST',
      '/conversations/${Uri.encodeComponent(conversationId)}/case/confirmations/${Uri.encodeComponent(receiptId)}',
      revision: revision,
    );
  }
}
