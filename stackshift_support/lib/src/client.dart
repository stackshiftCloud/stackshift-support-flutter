import 'package:flutter/foundation.dart';
import 'models.dart';
import 'realtime.dart';
import 'transport.dart';
import 'call_media.dart';

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

class StackshiftSupportClient extends SupportTransport {
  StackshiftSupportClient({
    required super.apiOrigin,
    required super.publishableKey,
    super.httpClient,
    super.requestTimeout,
    super.sessionStorage,
    this.deepLinkScheme = 'stackshift-support',
  });
  final String deepLinkScheme;
  final ticketsChanged = ValueNotifier<int>(0);
  final branding = ValueNotifier<SupportBranding?>(null);
  SupportCallMediaEngine? callMedia;
  final callRequests = SupportCallRequests();
  void openCall(String callId) => callRequests.open(callId);
  String? locale;
  Future<SupportBranding>? _branding;
  final _logos = <String, Future<Uint8List?>>{};
  SupportRealtime? _realtime;
  SupportRealtime get realtime => _realtime ??= SupportRealtime(this);
  @visibleForTesting
  set realtime(SupportRealtime value) => _realtime = value;
  String? requestedConversationId;
  int navigationVersion = 0;
  void openConversation(String id) {
    if (id.isEmpty) return;
    requestedConversationId = id;
    navigationVersion++;
    refreshConversations();
  }

  bool handleDeepLink(Uri uri) {
    final id = conversationId(uri);
    if (id == null) return false;
    openConversation(id);
    return true;
  }

  bool handlePush(Map<String, dynamic> data) {
    final id = conversationIdFromPush(data);
    if (id == null) return false;
    openConversation(id);
    return true;
  }

  Uri deepLink(String conversationId) => Uri.parse(
    '$deepLinkScheme://conversation/${Uri.encodeComponent(conversationId)}',
  );

  String? conversationIdFromPush(Map<String, dynamic> data) {
    final id = data['conversation_id'];
    if (id is String && _uuid.hasMatch(id)) return id;
    final link = data['deep_link'];
    final uri = link is String ? Uri.tryParse(link) : null;
    return uri == null ? null : conversationId(uri);
  }

  @override
  void destroy() {
    requestedConversationId = null;
    super.destroy();
  }

  @override
  void dispose() {
    _realtime?.close();
    super.dispose();
    ticketsChanged.dispose();
    branding.dispose();
  }

  Future<SupportVisitorProfile> profile() async =>
      SupportVisitorProfile.fromJson(await request('GET', '/profile'));
  Future<SupportVisitorProfile> setProfile({
    String? displayName,
    String? email,
  }) async {
    final name = displayName?.trim() ?? '';
    final address = email?.trim() ?? '';
    if (name.isEmpty && address.isEmpty) {
      throw ArgumentError('A name or email is required');
    }
    return SupportVisitorProfile.fromJson(
      await request(
        'PUT',
        '/profile',
        body: {
          if (name.isNotEmpty) 'display_name': name,
          if (address.isNotEmpty) 'email': address,
        },
      ),
    );
  }

  Future<Map<String, dynamic>> bootstrap() => request(
    'POST',
    '/bootstrap',
    body: {'publishable_key': publishableKey},
    authenticated: false,
  );
  Future<SupportBranding> loadBranding({bool reload = false}) {
    if (!reload && _branding != null) return _branding!;
    final pending = bootstrap().then(SupportBranding.fromJson);
    _branding = pending;
    pending.then(
      (value) {
        if (_branding == pending) branding.value = value;
      },
      onError: (Object _) {
        if (_branding == pending) _branding = null;
      },
    );
    return pending;
  }

  Future<Uint8List?> brandLogo(String assetPath) {
    const prefix = '/support/native/v1';
    if (!assetPath.startsWith('$prefix/assets/')) return Future.value(null);
    return _logos[assetPath] ??=
        responseFor('GET', assetPath.substring(prefix.length))
            .then<Uint8List?>((response) => response.bodyBytes)
            .catchError((Object _) {
              _logos.remove(assetPath);
              return null;
            });
  }

  Future<SupportAvailability> availability() async =>
      SupportAvailability.fromJson(
        await request('GET', '/availability${_query({'locale': locale})}'),
      );
  Future<List<SupportHelpArticle>> searchHelp(String query) async => jsonItems(
    (await request(
      'GET',
      '/knowledge/search${_query({'q': query.trim(), 'locale': locale})}',
    ))['items'],
  ).map(SupportHelpArticle.fromJson).toList();
  Future<SupportHelpArticleDetail> helpArticle(
    SupportHelpArticle article,
  ) async => SupportHelpArticleDetail.fromJson(
    await request(
      'GET',
      '/knowledge/articles/${Uri.encodeComponent(article.locale)}/${Uri.encodeComponent(article.slug)}',
    ),
  );
  Future<List<Map<String, dynamic>>> conversations({String? cursor}) async =>
      jsonItems(
        (await request(
          'GET',
          '/conversations${_query({'cursor': cursor})}',
        ))['items'],
      );
  Future<SupportConversationPage> conversationPage({String? cursor}) async =>
      SupportConversationPage(
        await request(
          'GET',
          '/conversations${_query({'cursor': cursor, 'locale': locale})}',
        ),
      );
  Future<SupportConversationPage> retainedConversations(
    String? lastKnownId,
  ) async {
    final epoch = generation;
    var page = await conversationPage();
    final items = [...page.items];
    while (lastKnownId != null &&
        !items.any((row) => row.id == lastKnownId) &&
        page.nextCursor != null) {
      assertGeneration(epoch);
      page = await conversationPage(cursor: page.nextCursor);
      items.addAll(page.items);
    }
    assertGeneration(epoch);
    return SupportConversationPage.retained(
      items,
      page.nextCursor,
      page.totalUnreadCount,
    );
  }

  Future<SupportConversation> conversation(
    String id,
  ) async => SupportConversation.fromJson(
    await request(
      'GET',
      '/conversations/${Uri.encodeComponent(id)}${_query({'locale': locale})}',
    ),
  );
  Future<Map<String, dynamic>> createConversation(
    String body,
    String idempotencyKey, {
    List<String> attachmentIds = const [],
  }) => request(
    'POST',
    '/conversations',
    body: {'body': body, 'attachment_ids': attachmentIds},
    idempotencyKey: idempotencyKey,
  );
  Future<List<SupportMessage>> messages(
    String id, {
    int? beforeSequence,
    int? afterSequence,
  }) async => (await messagePage(
    id,
    beforeSequence: beforeSequence,
    afterSequence: afterSequence,
  )).items;
  Future<SupportMessagePage> messagePage(
    String id, {
    int? beforeSequence,
    int? afterSequence,
  }) async => SupportMessagePage(
    await request(
      'GET',
      '/conversations/${Uri.encodeComponent(id)}/messages${_query({'before_sequence': beforeSequence?.toString(), 'after_sequence': afterSequence?.toString(), 'locale': locale})}',
    ),
  );
  Future<SupportMessage> send(
    String id,
    String body,
    String idempotencyKey, {
    List<String> attachmentIds = const [],
  }) async => SupportMessage.fromJson(
    await request(
      'POST',
      '/conversations/${Uri.encodeComponent(id)}/messages',
      body: {'body': body, 'attachment_ids': attachmentIds},
      idempotencyKey: idempotencyKey,
    ),
  );
  Future<void> markRead(String id, int sequence) => request(
    'PUT',
    '/conversations/${Uri.encodeComponent(id)}/read-position',
    body: {'sequence': sequence},
  );
  Future<Map<String, dynamic>> tickets({String? cursor}) =>
      request('GET', '/tickets${_query({'cursor': cursor})}');
  Future<Map<String, dynamic>> ticket(String id) =>
      request('GET', '/tickets/${Uri.encodeComponent(id)}');
  Future<Map<String, dynamic>> createTicket(
    Map<String, dynamic> ticket,
    String idempotencyKey,
  ) =>
      request('POST', '/tickets', body: ticket, idempotencyKey: idempotencyKey);
  Future<Map<String, dynamic>> replyToTicket(
    String id,
    String body,
    String idempotencyKey, {
    List<String> attachmentIds = const [],
  }) => request(
    'POST',
    '/tickets/${Uri.encodeComponent(id)}/replies',
    body: {'body': body, 'attachment_ids': attachmentIds},
    idempotencyKey: idempotencyKey,
  );
  Future<Map<String, dynamic>> reserveAttachment(
    String filename,
    String contentType,
    int byteSize,
    String sha256, {
    Future<void>? cancellation,
    bool audio = false,
  }) => request(
    'POST',
    audio ? '/audio' : '/attachments',
    body: {
      'filename': filename,
      'content_type': contentType,
      'byte_size': byteSize,
      'sha256': sha256,
      if (audio) 'source_channel': 'flutter',
    },
    cancellation: cancellation,
  );
  Future<void> completeAttachment(
    String id, {
    Future<void>? cancellation,
    bool audio = false,
  }) => request(
    'POST',
    '/${audio ? 'audio' : 'attachments'}/${Uri.encodeComponent(id)}/complete',
    body: {},
    cancellation: cancellation,
  );
  Future<SupportAttachment> attachmentStatus(
    String id, {
    Future<void>? cancellation,
  }) async => SupportAttachment.fromJson(
    await request(
      'GET',
      '/attachments/${Uri.encodeComponent(id)}/status',
      cancellation: cancellation,
    ),
  );
  Future<void> registerPush(
    String token,
    String appId, {
    required String platform,
  }) => request(
    'PUT',
    '/devices',
    body: {'platform': platform, 'app_id': appId, 'token': token},
  );
  Future<Map<String, dynamic>> registerDevice(
    String token,
    String appId, {
    required String platform,
  }) => request(
    'PUT',
    '/devices',
    body: {'platform': platform, 'app_id': appId, 'token': token},
  );
  Future<void> revokeDevice(String id) =>
      request('DELETE', '/devices/${Uri.encodeComponent(id)}');
  String? conversationId(Uri link) =>
      {
            'stackshift-support',
            deepLinkScheme.toLowerCase(),
          }.contains(link.scheme.toLowerCase()) &&
          link.host == 'conversation' &&
          link.pathSegments.length == 1 &&
          _uuid.hasMatch(link.pathSegments.first) &&
          !link.hasQuery &&
          !link.hasFragment
      ? link.pathSegments.first
      : null;
}

String _query(Map<String, String?> values) {
  final populated = <String, String>{
    for (final item in values.entries)
      if (item.value != null) item.key: item.value!,
  };
  return populated.isEmpty ? '' : '?${Uri(queryParameters: populated).query}';
}
