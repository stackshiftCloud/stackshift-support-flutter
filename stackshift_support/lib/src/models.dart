import 'dart:math';

class SupportSession {
  const SupportSession(
    this.accessToken,
    this.refreshToken, {
    this.sessionId,
    this.accessExpiresAt,
    this.absoluteExpiresAt,
    this.identified = false,
    this.subject,
  });
  final String accessToken;
  final String refreshToken;
  final String? sessionId, accessExpiresAt, absoluteExpiresAt, subject;
  final bool identified;
  factory SupportSession.fromJson(
    Map<String, dynamic> value, {
    bool identified = false,
    String? subject,
  }) => SupportSession(
    value['access_token'] as String,
    value['refresh_token'] as String,
    sessionId: value['session_id'] as String?,
    accessExpiresAt: value['access_expires_at'] as String?,
    absoluteExpiresAt: value['absolute_expires_at'] as String?,
    identified: identified,
    subject: subject,
  );
  SupportSession rotated(Map<String, dynamic> value) => SupportSession.fromJson(
    {
      'session_id': sessionId,
      'absolute_expires_at': absoluteExpiresAt,
      for (final entry in value.entries)
        if (entry.value != null) entry.key: entry.value,
    },
    identified: identified,
    subject: subject,
  );
  Map<String, dynamic> toJson() => {
    'session_id': sessionId,
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'access_expires_at': accessExpiresAt,
    'absolute_expires_at': absoluteExpiresAt,
    'identified': identified,
    'subject': subject,
  };
}

class SupportAttachment {
  const SupportAttachment({
    required this.id,
    required this.filename,
    required this.state,
    required this.byteSize,
    required this.contentType,
  });
  final String id, filename, state, contentType;
  final int byteSize;
  bool get ready => state == 'ready';
  factory SupportAttachment.fromJson(Map<String, dynamic> value) =>
      SupportAttachment(
        id: value['id'] as String,
        filename: value['filename'] as String,
        state: value['state'] as String,
        byteSize: value['byte_size'] as int,
        contentType:
            value['detected_content_type'] as String? ??
            value['declared_content_type'] as String,
      );
}

class SupportMessage {
  const SupportMessage({
    required this.id,
    required this.body,
    required this.createdAt,
    this.conversationId = '',
    this.sequence = 0,
    this.authorType = 'system',
    this.authorId,
    this.aiGenerated = false,
    this.redactedAt,
    this.attachments = const [],
    this.systemEvent,
    this.aiChecks = const [],
  });
  final String id, conversationId, body, authorType;
  final String? authorId, systemEvent;
  final int sequence;
  final DateTime createdAt;
  final DateTime? redactedAt;
  final bool aiGenerated;
  final List<SupportAttachment> attachments;
  final List<SupportAICheck> aiChecks;
  factory SupportMessage.fromJson(Map<String, dynamic> value) => SupportMessage(
    id: value['id'] as String,
    body: value['body'] as String? ?? '',
    conversationId: value['conversation_id'] as String,
    sequence: value['sequence'] as int,
    authorType: value['author_type'] as String,
    authorId: value['author_id'] as String?,
    aiGenerated: value['ai_generated'] == true,
    systemEvent: value['system_event'] as String?,
    redactedAt: DateTime.tryParse(value['redacted_at'] as String? ?? ''),
    createdAt: DateTime.parse(value['created_at'] as String),
    attachments: List.unmodifiable(
      jsonItems(value['attachments']).map(SupportAttachment.fromJson),
    ),
    aiChecks: SupportAICheck.list(value['ai_checks']),
  );
}

class SupportAICheck {
  const SupportAICheck({required this.label, required this.detail});
  final String label, detail;
  static List<SupportAICheck> list(dynamic value) => List.unmodifiable(
    (value is List ? value : const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => SupportAICheck(
            label: item['label'] as String? ?? '',
            detail: item['detail'] as String? ?? '',
          ),
        )
        .where((item) => item.label.isNotEmpty),
  );
}

class SupportHandover {
  const SupportHandover({
    required this.handedOverAt,
    this.checks = const [],
    this.expectedWaitLabel,
  });
  final DateTime handedOverAt;
  final List<SupportAICheck> checks;
  final String? expectedWaitLabel;
  static SupportHandover? fromJson(dynamic value) {
    if (value is! Map<String, dynamic>) return null;
    final at = DateTime.tryParse(value['handed_over_at'] as String? ?? '');
    if (at == null) return null;
    final wait = (value['expected_wait_label'] as String?)?.trim();
    return SupportHandover(
      handedOverAt: at,
      checks: SupportAICheck.list(value['checks']),
      expectedWaitLabel: wait == null || wait.isEmpty ? null : wait,
    );
  }
}

class SupportConversation {
  const SupportConversation({
    required this.id,
    required this.state,
    required this.createdAt,
    required this.lastActivityAt,
    this.unreadCount = 0,
    this.lastMessagePreview,
    this.lastMessageAuthorType,
    this.aiState,
    this.handover,
    this.title,
    this.lastMessageAuthorName,
    this.lastMessageAiGenerated = false,
  });
  final String id, state;
  final String? lastMessagePreview, lastMessageAuthorType, aiState, title;
  final String? lastMessageAuthorName;
  final bool lastMessageAiGenerated;
  final SupportHandover? handover;
  bool get waitingForPerson => aiState == 'waiting_for_person';
  final int unreadCount;
  final DateTime createdAt, lastActivityAt;
  bool get canReply =>
      const {'open', 'pending', 'snoozed', 'resolved'}.contains(state);
  factory SupportConversation.fromJson(Map<String, dynamic> value) =>
      SupportConversation(
        id: value['id'] as String,
        state: value['state'] as String,
        createdAt: DateTime.parse(value['created_at'] as String),
        lastActivityAt: DateTime.parse(value['last_activity_at'] as String),
        unreadCount: value['unread_count'] as int,
        lastMessagePreview: value['last_message_preview'] as String?,
        lastMessageAuthorType: value['last_message_author_type'] as String?,
        lastMessageAuthorName:
            (value['last_message_author_name'] as String?)?.trim().isEmpty ??
                true
            ? null
            : (value['last_message_author_name'] as String).trim(),
        lastMessageAiGenerated: value['last_message_ai_generated'] == true,
        aiState: value['ai_state'] as String?,
        handover: SupportHandover.fromJson(value['handover']),
        title: (value['title'] as String?)?.trim().isEmpty ?? true
            ? null
            : (value['title'] as String).trim(),
      );
}

class SupportConversationPage {
  SupportConversationPage.retained(
    this.items,
    this.nextCursor,
    this.totalUnreadCount,
  );
  SupportConversationPage(Map<String, dynamic> value)
    : items = jsonItems(
        value['items'],
      ).map(SupportConversation.fromJson).toList(),
      nextCursor = value['next_cursor'] as String?,
      totalUnreadCount = value['total_unread_count'] as int;
  final List<SupportConversation> items;
  final String? nextCursor;
  final int totalUnreadCount;
}

class SupportMessagePage {
  SupportMessagePage(Map<String, dynamic> value)
    : items = jsonItems(value['items']).map(SupportMessage.fromJson).toList(),
      previousSequence = value['previous_sequence'] as int?,
      nextSequence = value['next_sequence'] as int?;
  final List<SupportMessage> items;
  final int? previousSequence, nextSequence;
}

class SupportRequestException implements Exception {
  const SupportRequestException(
    this.statusCode, [
    this.code = 'request_failed',
    this.details = const {},
  ]);
  final int statusCode;
  final String code;
  final Map<String, dynamic> details;
  bool get definitive => [400, 404, 413, 422].contains(statusCode);
}

class SupportSessionChanged implements Exception {
  const SupportSessionChanged();
}

class SupportSendIntent {
  SupportSendIntent(this.body, Iterable<String> attachmentIds)
    : attachmentIds = List.unmodifiable(attachmentIds),
      key = supportIntentKey();
  final String body, key;
  final List<String> attachmentIds;
}

class SupportDraft {
  String body = '';
  List<SupportAttachment> attachments = [];
  SupportSendIntent? intent;
  Object? sendError;
  bool sending = false;
}

String supportIntentKey() {
  final random = Random.secure();
  return List.generate(
    24,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

List<Map<String, dynamic>> jsonItems(dynamic value) =>
    (value as List<dynamic>? ?? []).cast<Map<String, dynamic>>();

class SupportVisitorProfile {
  const SupportVisitorProfile({
    this.displayName,
    this.email,
    this.emailVerified = false,
    this.identified = false,
  });
  factory SupportVisitorProfile.fromJson(Map<String, dynamic> json) =>
      SupportVisitorProfile(
        displayName: json['display_name'] as String?,
        email: json['email'] as String?,
        emailVerified: json['email_verified'] == true,
        identified: json['identified'] == true,
      );
  final String? displayName, email;
  final bool emailVerified, identified;
}

class SupportBranding {
  const SupportBranding({
    this.brandName,
    this.primaryColor,
    this.logoAssetPath,
    this.logoUrl,
    this.locale,
    this.quickQuestions = const {},
    this.showAttribution = false,
    this.callsEnabled = false,
  });
  final String? brandName, primaryColor, logoAssetPath, logoUrl, locale;
  final Map<String, List<String>> quickQuestions;
  final bool showAttribution, callsEnabled;
  factory SupportBranding.fromJson(Map<String, dynamic> value) {
    final messenger = value['messenger'] is Map<String, dynamic>
        ? value['messenger'] as Map<String, dynamic>
        : const <String, dynamic>{};
    String? text(dynamic item) =>
        item is String && item.trim().isNotEmpty ? item.trim() : null;
    final questions = messenger['quick_questions'];
    return SupportBranding(
      brandName: text(value['brand_name']),
      primaryColor: text(messenger['primary_color']),
      logoAssetPath: text(messenger['logo_asset_path']),
      logoUrl: text(messenger['logo_url']),
      locale: text(messenger['locale']),
      quickQuestions: {
        if (questions is Map)
          for (final entry in questions.entries)
            if (entry.key is String && entry.value is List)
              entry.key as String: List.unmodifiable(
                (entry.value as List).whereType<String>().where(
                  (item) => item.trim().isNotEmpty,
                ),
              ),
      },
      showAttribution: value['show_attribution'] == true,
      callsEnabled:
          value['calls'] is Map && (value['calls'] as Map)['enabled'] == true,
    );
  }
  List<String> questionsFor(String language) {
    final own = quickQuestions[language];
    if (own != null && own.isNotEmpty) return own;
    return quickQuestions[locale] ?? const [];
  }
}

class SupportTeamMember {
  const SupportTeamMember(this.displayName);
  final String displayName;
  String get initials {
    final first = displayName.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? '?' : first.substring(0, 1).toUpperCase();
  }
}

class SupportAvailability {
  const SupportAvailability({
    this.open = true,
    this.awayMessage,
    this.replyTimeLabel,
    this.members = const [],
    this.aiAnswersNow = false,
    this.replyMinutes,
  });
  final bool open, aiAnswersNow;
  final int? replyMinutes;
  final String? awayMessage, replyTimeLabel;
  final List<SupportTeamMember> members;
  factory SupportAvailability.fromJson(Map<String, dynamic> value) {
    String? text(dynamic item) =>
        item is String && item.trim().isNotEmpty ? item.trim() : null;
    final team = value['team'] is Map<String, dynamic>
        ? value['team'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final ai = value['ai'] is Map<String, dynamic>
        ? value['ai'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return SupportAvailability(
      open: value['open'] != false,
      awayMessage: text(value['away_message']),
      replyTimeLabel:
          text(team['reply_time_label']) ?? text(value['expected_response']),
      members: List.unmodifiable(
        (team['members'] is List ? team['members'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map((item) => text(item['display_name']))
            .whereType<String>()
            .map(SupportTeamMember.new),
      ),
      aiAnswersNow: ai['answers_now'] == true,
      replyMinutes: team['reply_minutes'] is num && team['reply_minutes'] > 0
          ? (team['reply_minutes'] as num).round()
          : null,
    );
  }
}

class SupportHelpArticle {
  const SupportHelpArticle({
    required this.locale,
    required this.slug,
    required this.title,
    this.summary = '',
    this.snippet = '',
  });
  final String locale, slug, title, summary, snippet;
  factory SupportHelpArticle.fromJson(Map<String, dynamic> value) =>
      SupportHelpArticle(
        locale: value['locale'] as String? ?? 'en',
        slug: value['slug'] as String? ?? '',
        title: value['title'] as String? ?? '',
        summary: value['summary'] as String? ?? '',
        snippet: value['snippet'] as String? ?? '',
      );
}

class SupportHelpArticleDetail {
  const SupportHelpArticleDetail({
    required this.title,
    this.summary = '',
    this.body = '',
  });
  final String title, summary, body;
  factory SupportHelpArticleDetail.fromJson(Map<String, dynamic> value) {
    final content = value['content'] is Map<String, dynamic>
        ? value['content'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return SupportHelpArticleDetail(
      title: value['title'] as String? ?? '',
      summary: value['summary'] as String? ?? '',
      body: supportPlainText(content['rendered_html'] as String? ?? ''),
    );
  }
}

String supportPlainText(String html) {
  const entities = {
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&#39;': "'",
    '&nbsp;': ' ',
  };
  var text = html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(
        RegExp(r'</(p|li|h[1-6]|div|pre|blockquote|tr)>', caseSensitive: false),
        '\n\n',
      )
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  for (final entry in entities.entries) {
    text = text.replaceAll(entry.key, entry.value);
  }
  return text
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
