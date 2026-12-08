import 'dart:async';
import 'package:flutter/material.dart';
import 'client.dart';
import 'copy.dart';
import 'models.dart';
import 'realtime.dart';
import 'support_icon.dart';
import 'widgets.dart';
import 'theme.dart';

class StackshiftSupportLauncher extends StatefulWidget {
  const StackshiftSupportLauncher({
    super.key,
    required this.client,
    required this.onPressed,
    this.languageCode,
    this.accentColor,
  });
  final StackshiftSupportClient client;
  final VoidCallback onPressed;
  final String? languageCode;
  final Color? accentColor;
  @override
  State<StackshiftSupportLauncher> createState() =>
      _StackshiftSupportLauncherState();
}

class _StackshiftSupportLauncherState extends State<StackshiftSupportLauncher>
    with WidgetsBindingObserver {
  int _unread = 0, _request = 0;
  SupportConversation? _preview;
  final _dismissed = <String>{};
  SupportRealtimeSubscription? _subscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.client.addListener(_changed);
    unawaited(widget.client.loadBranding().then((_) {}, onError: (_) {}));
    _sync();
  }

  @override
  void didUpdateWidget(covariant StackshiftSupportLauncher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      oldWidget.client.removeListener(_changed);
      widget.client.addListener(_changed);
      _sync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _sync(foreground: state == AppLifecycleState.resumed);

  void _changed() => _sync();

  void _sync({bool? foreground}) {
    final active =
        (foreground ??
            (WidgetsBinding.instance.lifecycleState == null ||
                WidgetsBinding.instance.lifecycleState ==
                    AppLifecycleState.resumed)) &&
        widget.client.isAuthenticated;
    _subscription?.cancel();
    _subscription = active
        ? widget.client.realtime.subscribe(
            onEvent: (action) {
              if (action.changesConversationList) unawaited(_refresh());
            },
            onPoll: () => unawaited(_refresh()),
          )
        : null;
    if (active) {
      unawaited(_refresh());
    } else if ((_unread != 0 || _preview != null) && mounted) {
      setState(() {
        _unread = 0;
        _preview = null;
      });
    }
  }

  Future<void> _refresh() async {
    final client = widget.client, request = ++_request;
    try {
      final page = await client.conversationPage();
      if (mounted && request == _request && client == widget.client) {
        setState(() {
          _unread = page.totalUnreadCount;
          _preview = page.items
              .where(
                (item) =>
                    item.unreadCount > 0 &&
                    item.lastMessageAuthorType != 'contact' &&
                    (item.lastMessagePreview ?? '').trim().isNotEmpty &&
                    !_dismissed.contains('${item.id}:${item.lastActivityAt}'),
              )
              .firstOrNull;
        });
      }
    } catch (_) {}
  }

  void _open() {
    final preview = _preview;
    if (preview != null) {
      setState(() {
        _dismissed.add('${preview.id}:${preview.lastActivityAt}');
        _preview = null;
      });
    }
    widget.onPressed();
  }

  Widget _card(BuildContext context, SupportCopy copy, SupportConversation item) {
    final p = SupportPalette.of(context);
    final name = item.lastMessageAuthorType == 'staff' &&
            !item.lastMessageAiGenerated
        ? item.lastMessageAuthorName
        : null;
    final who = name?.split(RegExp(r'\s+')).first ?? copy.t(SupportText.ai);
    return SizedBox(
      width: 300,
      child: Material(
        color: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Color(0x59000000),
                offset: Offset(0, 12),
                blurRadius: 32,
              ),
            ],
          ),
          child: InkWell(
            onTap: _open,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  name == null
                      ? SupportBrandMark(client: widget.client, size: 32, ai: true)
                      : SupportTintedAvatar(name, size: 32, fontSize: 12),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$who · ${supportShortWhen(context, copy, item.lastActivityAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SupportType.meta.copyWith(color: p.muted),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.lastMessagePreview!.trim(),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            height: 19 / 14,
                            color: p.fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = SupportCopy.of(context, widget.languageCode);
    final host = Theme.of(context).scaffoldBackgroundColor;
    return ValueListenableBuilder(
      valueListenable: widget.client.branding,
      builder: (context, branding, _) {
        final accent =
            widget.accentColor ??
            supportParseColor(branding?.primaryColor) ??
            supportDefaultAccent;
        final onAccent = supportOnAccent(accent);
        final preview = _preview;
        final label = _unread > 0
            ? '${copy.t(SupportText.openSupport)}, $_unread ${copy.t(SupportText.unread)}'
            : copy.t(SupportText.openSupport);
        final button = SizedBox.square(
          dimension: 56,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Semantics(
                button: true,
                label: label,
                excludeSemantics: true,
                child: Tooltip(
                  message: copy.t(SupportText.openSupport),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x59000000),
                          offset: Offset(0, 6),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                    child: Material(
                      color: accent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _open,
                        child: Center(
                          child: SupportIcon(
                            SupportIconGlyph.launcher,
                            size: 24,
                            stroke: 2,
                            color: onAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (_unread > 0)
                Positioned(
                  top: -4,
                  right: -4,
                  child: ExcludeSemantics(
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      height: 20,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [BoxShadow(color: host, spreadRadius: 2)],
                      ),
                      child: Text(
                        _unread > 99 ? '99+' : '$_unread',
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (preview != null) ...[
              SupportTheme(
                client: widget.client,
                accentColor: widget.accentColor,
                child: Builder(
                  builder: (context) => _card(context, copy, preview),
                ),
              ),
              const SizedBox(height: 12),
            ],
            button,
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.client.removeListener(_changed);
    super.dispose();
  }
}
