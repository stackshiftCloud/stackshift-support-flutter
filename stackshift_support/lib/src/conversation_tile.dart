import 'package:flutter/material.dart';
import 'client.dart';
import 'copy.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

String supportConversationPreview(SupportConversation item, SupportCopy copy) {
  final preview = item.lastMessagePreview ?? '';
  if (item.lastMessageAuthorType == 'contact') {
    return copy.format(SupportText.youSaid, 'text', preview);
  }
  if (item.lastMessageAiGenerated) {
    return copy.format(SupportText.aiSaid, 'text', preview);
  }
  if (item.lastMessageAuthorName case final name?) {
    return copy
        .t(SupportText.nameSaid)
        .replaceAll('{name}', name.split(RegExp(r'\s+')).first)
        .replaceAll('{text}', preview);
  }
  return preview;
}

String? supportConversationSubtitle(
  SupportConversation item,
  SupportCopy copy,
) {
  final preview = item.lastMessagePreview;
  if (item.title == null || preview == null || preview.isEmpty) return null;
  return supportConversationPreview(item, copy);
}

String supportConversationTitle(SupportConversation item, SupportCopy copy) {
  if (item.title case final title?) return title;
  final preview = item.lastMessagePreview;
  if (preview == null || preview.isEmpty) {
    return copy.t(switch (item.state) {
      'pending' => SupportText.statePending,
      'snoozed' => SupportText.stateSnoozed,
      'resolved' => SupportText.stateResolved,
      _ => SupportText.stateOpen,
    });
  }
  return item.lastMessageAuthorType == 'contact'
      ? copy.format(SupportText.youSaid, 'text', preview)
      : preview;
}

class SupportConversationTile extends StatelessWidget {
  const SupportConversationTile({
    super.key,
    required this.client,
    required this.item,
    required this.copy,
    required this.onTap,
  });
  final StackshiftSupportClient client;
  final SupportConversation item;
  final SupportCopy copy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    final unread = item.unreadCount > 0;
    final status = supportConversationStatus(item);
    final staffName = item.lastMessageAuthorType == 'staff'
        ? item.lastMessageAuthorName
        : null;
    return Semantics(
      button: true,
      label: unread
          ? '${copy.t(SupportText.unread)}: ${item.unreadCount}'
          : null,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.line)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              staffName != null && !item.lastMessageAiGenerated
                  ? SupportTintedAvatar(
                      staffName,
                      size: 40,
                      fontSize: 15,
                      ring: p.bg,
                    )
                  : SupportBrandMark(
                      client: client,
                      size: 40,
                      ai: item.lastMessageAiGenerated || item.aiState != null,
                    ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            supportConversationTitle(item, copy),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SupportType.body.copyWith(
                              color: p.fg,
                              fontWeight: FontWeight.w600,
                              leadingDistribution: TextLeadingDistribution.even,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          supportShortWhen(context, copy, item.lastActivityAt),
                          style: SupportType.meta.copyWith(
                            color: p.muted,
                            height: 21 / 12,
                            leadingDistribution: TextLeadingDistribution.even,
                          ),
                        ),
                      ],
                    ),
                    if (supportConversationSubtitle(item, copy)
                        case final subtitle?)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SupportType.label.copyWith(
                            color: p.muted,
                            height: 21 / 14,
                          ),
                        ),
                      ),
                    if (status != null || unread)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: SupportStatusChip(
                                  conversation: item,
                                  copy: copy,
                                ),
                              ),
                            ),
                            if (unread)
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: p.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
