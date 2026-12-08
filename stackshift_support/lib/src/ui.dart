import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'client.dart';
import 'copy.dart';
import 'models.dart';
import 'support_icon.dart';
import 'theme.dart';
import 'upload.dart';
import 'voice.dart';
import 'widgets.dart';

abstract final class SupportSpacing {
  static const page = 16.0;
  static const gap = 8.0;
  static const target = 48.0;
}

class SupportFeedback extends StatelessWidget {
  const SupportFeedback({
    super.key,
    required this.text,
    this.action,
    this.onAction,
  });
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(SupportSpacing.gap),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

class SupportMessageTile extends StatefulWidget {
  const SupportMessageTile({
    super.key,
    required this.client,
    required this.message,
    required this.copy,
    this.groupStart = true,
    this.groupEnd = true,
    this.replies = const [],
    this.onReply,
  });
  final StackshiftSupportClient client;
  final SupportMessage message;
  final SupportCopy copy;
  final bool groupStart, groupEnd;
  final List<String> replies;
  final ValueChanged<String>? onReply;
  @override
  State<SupportMessageTile> createState() => _SupportMessageTileState();
}

class _SupportMessageTileState extends State<SupportMessageTile> {
  String? _downloading;
  bool _failed = false;
  Future<void> _download(SupportAttachment file) async {
    setState(() {
      _downloading = file.id;
      _failed = false;
    });
    try {
      await saveSupportFile(widget.client, file);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message, copy = widget.copy;
    final p = SupportPalette.of(context);
    final isUser = message.authorType == 'contact';
    final body = message.redactedAt != null
        ? copy.t(SupportText.removed)
        : message.body;
    if (message.systemEvent != null ||
        (message.authorType == 'system' &&
            !message.aiGenerated &&
            message.attachments.isEmpty)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          body,
          textAlign: TextAlign.center,
          style: SupportType.meta.copyWith(color: p.muted),
        ),
      );
    }
    final author = message.aiGenerated
        ? SupportText.ai
        : message.authorType == 'staff'
        ? SupportText.team
        : SupportText.system;
    final files = message.redactedAt == null
        ? message.attachments
        : const <SupportAttachment>[];
    final voiceOnly =
        body.isEmpty &&
        files.isNotEmpty &&
        files.every((file) => supportIsVoiceNote(file) && file.ready);
    const big = Radius.circular(20), tail = Radius.circular(6);
    final radius = isUser
        ? const BorderRadius.only(
            topLeft: big,
            topRight: big,
            bottomLeft: big,
            bottomRight: tail,
          )
        : const BorderRadius.only(
            topLeft: tail,
            topRight: big,
            bottomLeft: big,
            bottomRight: big,
          );
    final bubble = DecoratedBox(
      decoration: BoxDecoration(
        color: isUser ? p.accentSoft : p.surface,
        borderRadius: radius,
        border: isUser ? null : Border.all(color: p.line),
      ),
      child: Padding(
        padding: voiceOnly
            ? const EdgeInsets.fromLTRB(8, 8, 12, 8)
            : const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (body.isNotEmpty)
              SelectableText(
                body,
                style: SupportType.body.copyWith(
                  color: p.fg,
                  fontStyle: message.redactedAt != null
                      ? FontStyle.italic
                      : null,
                ),
              ),
            for (final (index, file) in files.indexed)
              if (supportIsVoiceNote(file) && file.ready)
                Padding(
                  padding: EdgeInsets.only(
                    top: body.isEmpty && index == 0 ? 0 : 8,
                  ),
                  child: SupportVoiceNote(
                    key: ValueKey(file.id),
                    client: widget.client,
                    file: file,
                    copy: copy,
                  ),
                )
              else
                Padding(
                  padding: EdgeInsets.only(top: body.isEmpty ? 0 : 8),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.fg,
                      backgroundColor: p.bg.withValues(alpha: 0.4),
                      side: BorderSide(color: p.line),
                      minimumSize: const Size(0, SupportSpacing.target),
                      alignment: Alignment.centerLeft,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: file.ready && _downloading == null
                        ? () => _download(file)
                        : null,
                    icon: _downloading == file.id
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : SupportIcon(
                            SupportIconGlyph.file,
                            size: 16,
                            color: p.muted,
                          ),
                    label: Text(
                      '${file.filename} · ${(file.byteSize / 1024).ceil()} KB · ${copy.t(file.ready ? SupportText.download : SupportText.scanning)}',
                      style: SupportType.meta,
                    ),
                  ),
                ),
            if (_failed)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  copy.t(SupportText.fileError),
                  style: SupportType.meta.copyWith(color: p.danger),
                ),
              ),
          ],
        ),
      ),
    );
    final meta = widget.groupEnd
        ? Padding(
            padding: EdgeInsets.only(
              top: 6,
              left: isUser ? 0 : 40,
              right: isUser ? 4 : 0,
            ),
            child: Text(
              isUser
                  ? supportTime(context, message.createdAt)
                  : '${copy.t(author)} · ${supportTime(context, message.createdAt)}',
              style: SupportType.meta.copyWith(color: p.muted),
            ),
          )
        : null;
    if (isUser) {
      return Padding(
        padding: EdgeInsets.only(top: widget.groupStart ? 12 : 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            LayoutBuilder(
              builder: (context, constraints) => Align(
                alignment: Alignment.centerRight,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.8,
                  ),
                  child: bubble,
                ),
              ),
            ),
            ?meta,
          ],
        ),
      );
    }
    final replies = widget.replies;
    return Padding(
      padding: EdgeInsets.only(top: widget.groupStart ? 12 : 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: 28,
                child: widget.groupEnd
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: message.aiGenerated
                            ? SupportBrandMark(
                                client: widget.client,
                                size: 28,
                                ai: true,
                              )
                            : SupportInitialsAvatar(
                                copy.t(author).characters.first,
                              ),
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final max = constraints.maxWidth * 0.86;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (message.aiChecks.isNotEmpty) ...[
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: max),
                            child: SupportChecksCard(
                              checks: message.aiChecks,
                              copy: copy,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: max),
                          child: bubble,
                        ),
                        if (replies.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final reply in replies)
                                _ReplyChip(
                                  label: reply,
                                  onTap: () => widget.onReply?.call(reply),
                                ),
                            ],
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
          ?meta,
        ],
      ),
    );
  }
}

class _ReplyChip extends StatelessWidget {
  const _ReplyChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    return Material(
      color: const Color(0x00000000),
      shape: StadiumBorder(side: BorderSide(color: p.strong)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Align(
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                height: 1.2,
                fontWeight: FontWeight.w500,
                color: p.fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SupportChecksCard extends StatelessWidget {
  const SupportChecksCard({
    super.key,
    required this.checks,
    required this.copy,
    this.title,
    this.bullets = false,
  });
  final List<SupportAICheck> checks;
  final SupportCopy copy;
  final String? title;
  final bool bullets;
  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    final count = checks.length == 1
        ? copy.t(SupportText.oneCheck)
        : copy.format(SupportText.checks, 'count', '${checks.length}');
    const small = TextStyle(fontSize: 13, height: 18 / 13);
    final item = small.copyWith(height: 19 / 13, color: p.fg2);
    return Container(
      padding: bullets
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bullets ? p.surface : p.bg,
        border: Border.all(color: p.line),
        borderRadius: bullets
            ? BorderRadius.circular(14)
            : const BorderRadius.only(
                topLeft: Radius.circular(6),
                topRight: Radius.circular(14),
                bottomLeft: Radius.circular(14),
                bottomRight: Radius.circular(14),
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              SupportIcon(
                SupportIconGlyph.sparkles,
                size: 15,
                stroke: 1.6,
                color: p.accentText,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title ?? copy.t(SupportText.checkedAccount),
                  style: small.copyWith(
                    color: p.fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!bullets) Text(count, style: small.copyWith(color: p.muted)),
            ],
          ),
          if (bullets) const SizedBox(height: 8),
          for (final check in checks)
            Padding(
              padding: EdgeInsets.only(top: bullets ? 0 : 7),
              child: bullets
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 18,
                          height: 19,
                          alignment: AlignmentDirectional.centerEnd,
                          padding: const EdgeInsetsDirectional.only(end: 5),
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: p.fg2,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '${check.label}: ${check.detail}',
                            style: item,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: SupportIcon(
                            SupportIconGlyph.check,
                            size: 15,
                            stroke: 2.4,
                            color: p.success,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(check.label, style: small.copyWith(color: p.fg2)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            check.detail,
                            textAlign: TextAlign.end,
                            style: small.copyWith(color: p.muted),
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

class SupportDayDivider extends StatelessWidget {
  const SupportDayDivider(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Row(
        children: [
          Expanded(child: Divider(color: p.line, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              label,
              style: SupportType.meta.copyWith(
                color: p.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(child: Divider(color: p.line, height: 1)),
        ],
      ),
    );
  }
}

class SupportLocale extends StatelessWidget {
  const SupportLocale({
    super.key,
    required this.languageCode,
    required this.builder,
  });
  final String? languageCode;
  final WidgetBuilder builder;
  @override
  Widget build(BuildContext context) {
    final language =
        languageCode ?? Localizations.localeOf(context).languageCode;
    return Localizations.override(
      context: context,
      locale: Locale(supportLanguage(language) == 'fr' ? 'fr' : 'en'),
      delegates: GlobalMaterialLocalizations.delegates,
      child: Builder(builder: builder),
    );
  }
}
