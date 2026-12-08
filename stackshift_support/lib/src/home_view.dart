import 'package:flutter/material.dart';
import 'client.dart';
import 'conversation_tile.dart';
import 'copy.dart';
import 'models.dart';
import 'support_icon.dart';
import 'theme.dart';
import 'widgets.dart';

class SupportHomeView extends StatefulWidget {
  const SupportHomeView({
    super.key,
    required this.client,
    required this.copy,
    required this.availability,
    required this.displayName,
    required this.recent,
    required this.onAsk,
    required this.onOpen,
    required this.onSearch,
  });
  final StackshiftSupportClient client;
  final SupportCopy copy;
  final SupportAvailability? availability;
  final String? displayName;
  final SupportConversation? recent;
  final ValueChanged<String> onAsk;
  final ValueChanged<String> onOpen;
  final VoidCallback onSearch;
  @override
  State<SupportHomeView> createState() => _SupportHomeViewState();
}

class _SupportHomeViewState extends State<SupportHomeView> {
  final _ask = TextEditingController();

  void _submit() {
    final text = _ask.text.trim();
    if (text.isEmpty) return;
    _ask.clear();
    widget.onAsk(text);
  }

  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context), copy = widget.copy;
    final name = widget.displayName?.trim().split(RegExp(r'\s+')).first ?? '';
    return ValueListenableBuilder<SupportBranding?>(
      valueListenable: widget.client.branding,
      builder: (context, branding, _) {
        final questions = branding?.questionsFor(copy.language) ?? const [];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          children: [
            Text(
              name.isEmpty
                  ? copy.t(SupportText.hiThere)
                  : copy.format(SupportText.hiName, 'name', name),
              style: SupportType.greeting.copyWith(color: p.fg),
            ),
            const SizedBox(height: 4),
            Text(
              copy.t(SupportText.lead),
              style: SupportType.body.copyWith(color: p.muted),
            ),
            if (_presence(context) case final presence?) ...[
              const SizedBox(height: 14),
              presence,
            ],
            const SizedBox(height: 14),
            _askField(p, copy),
            if (widget.recent case final recent?) ...[
              const SizedBox(height: 14),
              _continue(context, recent),
            ],
            if (questions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                copy.t(SupportText.quickQuestions),
                style: SupportType.label.copyWith(
                  color: p.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              SupportCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < questions.length; i++)
                      InkWell(
                        onTap: () => widget.onAsk(questions[i]),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 46),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            border: i == 0
                                ? null
                                : Border(top: BorderSide(color: p.line)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  child: Text(
                                    questions[i],
                                    style: SupportType.body.copyWith(
                                      color: p.fg,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SupportIcon(
                                SupportIconGlyph.chevronRight,
                                size: 16,
                                color: p.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Semantics(
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(28),
                onTap: widget.onSearch,
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: p.raised,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Row(
                    children: [
                      SupportIcon(
                        SupportIconGlyph.search,
                        size: 18,
                        color: p.muted,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        copy.t(SupportText.searchHelp),
                        style: SupportType.body.copyWith(color: p.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _askField(SupportPalette p, SupportCopy copy) => Container(
    height: 50,
    padding: const EdgeInsets.only(left: 17, right: 7),
    decoration: BoxDecoration(
      color: p.raised,
      borderRadius: BorderRadius.circular(28),
    ),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _ask,
            textInputAction: TextInputAction.send,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _submit(),
            style: SupportType.body.copyWith(color: p.fg),
            decoration: InputDecoration(
              hintText: copy.t(SupportText.askQuestion),
              hintStyle: SupportType.body.copyWith(color: p.muted),
              filled: false,
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: copy.t(SupportText.sendQuestion),
          excludeSemantics: true,
          child: Tooltip(
            message: copy.t(SupportText.sendQuestion),
            child: Material(
              color: p.accent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _submit,
                child: SizedBox.square(
                  dimension: 36,
                  child: Center(
                    child: SupportIcon(
                      SupportIconGlyph.send,
                      size: 18,
                      stroke: 2.2,
                      color: p.onAccent,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget? _presence(BuildContext context) {
    final value = widget.availability, copy = widget.copy;
    if (value == null) return null;
    final p = SupportPalette.of(context);
    final team =
        value.members.isNotEmpty || value.replyTimeLabel != null || !value.open;
    if (!value.aiAnswersNow && !team) return null;
    final teamDetail = value.open
        ? value.replyTimeLabel
        : [
            value.awayMessage,
            value.replyTimeLabel,
          ].whereType<String>().join(' ').ifEmpty(copy.t(SupportText.teamAway));
    Widget row(Widget lead, String title, String? detail, [Widget? trailing]) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              lead,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: SupportType.body.copyWith(
                        color: p.fg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        style: SupportType.label.copyWith(color: p.muted),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing],
            ],
          ),
        );
    return Semantics(
      container: true,
      label: copy.t(SupportText.whoIsHere),
      child: SupportCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            if (value.aiAnswersNow)
              row(
                SupportBrandMark(client: widget.client, size: 32, ai: true),
                copy.t(SupportText.ai),
                copy.t(SupportText.aiDetail),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: p.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      copy.t(SupportText.now),
                      style: SupportType.meta.copyWith(color: p.success),
                    ),
                  ],
                ),
              ),
            if (value.aiAnswersNow && team) Divider(height: 1, color: p.line),
            if (team)
              row(
                value.members.isEmpty
                    ? Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.raised,
                          shape: BoxShape.circle,
                        ),
                        child: SupportIcon(
                          SupportIconGlyph.users,
                          size: 16,
                          color: p.muted,
                        ),
                      )
                    : SupportTeamStack(members: value.members),
                copy.t(SupportText.team),
                teamDetail,
              ),
          ],
        ),
      ),
    );
  }

  Widget _continue(BuildContext context, SupportConversation recent) {
    final p = SupportPalette.of(context), copy = widget.copy;
    final status = supportConversationStatus(recent);
    final minutes = widget.availability?.replyMinutes;
    final wait = recent.waitingForPerson && minutes != null
        ? copy.format(SupportText.aboutMinutes, 'n', '$minutes')
        : null;
    final line = [if (status != null) copy.t(status), ?wait].join(' · ');
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onOpen(recent.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              SupportBrandMark(
                client: widget.client,
                size: 36,
                ai: recent.aiState != null || recent.lastMessageAiGenerated,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy.t(SupportText.continueLabel),
                      style: SupportType.meta.copyWith(color: p.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      supportConversationTitle(recent, copy),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SupportType.body.copyWith(
                        color: p.fg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (line.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SupportType.label.copyWith(
                          color: recent.waitingForPerson ? p.warning : p.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (recent.unreadCount > 0) ...[
                const SizedBox(width: 12),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: p.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _ask.dispose();
    super.dispose();
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
