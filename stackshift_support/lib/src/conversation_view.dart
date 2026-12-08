import 'dart:async';
import 'package:flutter/material.dart';
import 'client.dart';
import 'composer.dart';
import 'conversation_controller.dart';
import 'copy.dart';
import 'models.dart';
import 'thread_parts.dart';
import 'support_icon.dart';
import 'theme.dart';
import 'ui.dart';
import 'case_view.dart';
import 'widgets.dart';

class SupportThreadCommands {
  VoidCallback? _reload, _latest;
  void reload() => _reload?.call();
  void latest() => _latest?.call();
}

class StackshiftConversationView extends StatefulWidget {
  const StackshiftConversationView({
    super.key,
    required this.client,
    this.conversationId,
    this.languageCode,
    this.onCreated,
    this.initialMessage,
    this.availability,
    this.strip,
    this.brightness,
    this.accentColor,
    this.commands,
  });
  final StackshiftSupportClient client;
  final String? conversationId;
  final String? languageCode;
  final ValueChanged<String>? onCreated;
  final String? initialMessage;
  final SupportAvailability? availability;
  final Widget? strip;
  final Brightness? brightness;
  final Color? accentColor;
  final SupportThreadCommands? commands;
  @override
  State<StackshiftConversationView> createState() =>
      _StackshiftConversationViewState();
}

class _StackshiftConversationViewState extends State<StackshiftConversationView>
    with WidgetsBindingObserver {
  late SupportConversationController _controller;
  final _scroll = ScrollController();
  bool _bottom = true;
  int _lastSequence = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bind();
    _scroll.addListener(_scrolled);
  }

  void _bind() {
    widget.client.locale = supportLanguage(
      widget.languageCode ??
          WidgetsBinding.instance.platformDispatcher.locale.toLanguageTag(),
    );
    _controller = SupportConversationController(
      widget.client,
      widget.conversationId,
    )..addListener(_changed);
    _controller.foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _controller.start();
    widget.commands
      ?.._reload = _controller.refresh
      .._latest = _latest;
    final first = widget.initialMessage?.trim() ?? '';
    if (widget.conversationId == null && first.isNotEmpty) {
      _controller.setBody(first);
      unawaited(
        _controller.send().then((id) {
          if (mounted && id != null) widget.onCreated?.call(id);
        }),
      );
    }
  }

  @override
  void didUpdateWidget(covariant StackshiftConversationView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client ||
        oldWidget.conversationId != widget.conversationId) {
      _controller.removeListener(_changed);
      _controller.dispose();
      _bottom = true;
      _lastSequence = 0;
      _bind();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _controller.setForeground(state == AppLifecycleState.resumed);
  void _changed() {
    if (!mounted) return;
    final last = _controller.messages.isEmpty
        ? 0
        : _controller.messages.last.sequence;
    final anchor = !_bottom && last > _lastSequence && _scroll.hasClients;
    final extent = _scroll.hasClients ? _scroll.position.maxScrollExtent : 0.0;
    final offset = _scroll.hasClients ? _scroll.offset : 0.0;
    _lastSequence = last;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_bottom && _scroll.hasClients && _scroll.offset > 0)
        _scroll.jumpTo(0);
      if (anchor && _scroll.hasClients) {
        _scroll.jumpTo(
          (offset + _scroll.position.maxScrollExtent - extent).clamp(
            0.0,
            _scroll.position.maxScrollExtent,
          ),
        );
      }
      _read();
    });
  }

  void _scrolled() {
    final bottom =
        !_scroll.hasClients || _scroll.offset <= SupportSpacing.target;
    if (bottom != _bottom) setState(() => _bottom = bottom);
    _read();
  }

  void _read() {
    if (_bottom && (ModalRoute.of(context)?.isCurrent ?? true))
      unawaited(_controller.markVisibleRead());
  }

  void _latest() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _bottom = true;
    _read();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final content = SupportLocale(
      languageCode: widget.languageCode,
      builder: _build,
    );
    if (Theme.of(context).extension<SupportPalette>() != null) return content;
    return SupportTheme(
      client: widget.client,
      brightness: widget.brightness,
      accentColor: widget.accentColor,
      child: content,
    );
  }

  List<Widget Function()> _thread(SupportCopy copy) {
    final c = _controller;
    final items = <Widget Function()>[
      () => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (c.messages.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                copy.t(SupportText.welcome),
                style: SupportType.label.copyWith(
                  color: SupportPalette.of(context).muted,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          SupportCaseView(controller: c, language: copy.language),
        ],
      ),
    ];
    if (c.previousSequence != null) {
      items.add(
        () => TextButton(
          onPressed: c.loadingOlder ? null : c.older,
          child: Text(
            copy.t(c.loadingOlder ? SupportText.loading : SupportText.older),
          ),
        ),
      );
    }
    final conversation = c.conversation;
    final handover = conversation?.handover;
    var handoverShown = handover == null;
    void addHandover() {
      handoverShown = true;
      items.add(() => SupportDayDivider(copy.t(SupportText.handedOver)));
      if (handover!.checks.isNotEmpty) {
        items.add(
          () => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SupportChecksCard(
              checks: handover.checks,
              copy: copy,
              title: copy.t(SupportText.handoverFindings),
              bullets: true,
            ),
          ),
        );
      }
      items.add(
        () => SupportIdentityCard(
          key: ValueKey('identity-${widget.client.generation}'),
          client: widget.client,
          copy: copy,
        ),
      );
    }

    final messages = c.messages;
    final latest = messages.isEmpty ? null : messages.last;
    final replies =
        latest != null &&
            latest.aiGenerated &&
            latest.redactedAt == null &&
            handover == null &&
            c.draft.body.trim().isEmpty &&
            c.draft.intent == null &&
            c.canSend
        ? [copy.t(SupportText.thatFixedIt), copy.t(SupportText.talkToPerson)]
        : const <String>[];
    for (var i = 0; i < messages.length; i++) {
      final message = messages[i];
      final previous = i == 0 ? null : messages[i - 1];
      final next = i == messages.length - 1 ? null : messages[i + 1];
      if (!handoverShown && message.createdAt.isAfter(handover!.handedOverAt)) {
        addHandover();
      }
      final newDay =
          previous == null ||
          !DateUtils.isSameDay(
            previous.createdAt.toLocal(),
            message.createdAt.toLocal(),
          );
      if (newDay) {
        items.add(
          () => SupportDayDivider(
            supportDayLabel(context, copy, message.createdAt),
          ),
        );
      }
      final crossesHandover =
          handover != null &&
          next != null &&
          !message.createdAt.isAfter(handover.handedOverAt) &&
          next.createdAt.isAfter(handover.handedOverAt);
      final start =
          newDay ||
          !_sameGroup(previous, message) ||
          (handover != null &&
              !previous.createdAt.isAfter(handover.handedOverAt) &&
              message.createdAt.isAfter(handover.handedOverAt));
      final end =
          next == null ||
          !_sameGroup(message, next) ||
          crossesHandover ||
          !DateUtils.isSameDay(
            message.createdAt.toLocal(),
            next.createdAt.toLocal(),
          );
      items.add(
        () => SupportMessageTile(
          key: ValueKey(message.id),
          client: widget.client,
          message: message,
          copy: copy,
          groupStart: start,
          groupEnd: end,
          replies: i == messages.length - 1 ? replies : const [],
          onReply: (text) {
            c.setBody(text);
            unawaited(c.send());
          },
        ),
      );
    }
    if (!handoverShown) addHandover();
    return items;
  }

  bool _sameGroup(SupportMessage a, SupportMessage b) =>
      a.authorType == b.authorType &&
      a.authorType != 'system' &&
      a.aiGenerated == b.aiGenerated &&
      a.authorId == b.authorId &&
      b.createdAt.difference(a.createdAt).inMinutes.abs() <= 5;

  Widget _build(BuildContext context) {
    final copy = SupportCopy.of(context, widget.languageCode);
    widget.client.locale = copy.language;
    final p = SupportPalette.of(context);
    if (!widget.client.isAuthenticated) {
      return ColoredBox(
        color: p.bg,
        child: Center(
          child: SupportFeedback(text: copy.t(SupportText.expired)),
        ),
      );
    }
    final c = _controller;
    final offline =
        supportOffline(c.loadError) || supportOffline(c.draft.sendError);
    final thread = _thread(copy);
    return ColoredBox(
      color: p.bg,
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            ?widget.strip,
            if (offline) SupportOfflineBanner(copy: copy),
            if (c.loading && !c.initialized) const LinearProgressIndicator(),
            if (c.loadError != null && !offline)
              SupportFeedback(
                text: copy.t(
                  c.unavailable
                      ? SupportText.unavailable
                      : SupportText.loadError,
                ),
                action: copy.t(SupportText.retry),
                onAction: c.refresh,
              ),
            if (c.readError != null)
              Text(
                copy.t(SupportText.readError),
                style: SupportType.meta.copyWith(color: p.muted),
              ),
            Expanded(
              child:
                  c.messages.isEmpty &&
                      c.caseStatus?.currentCase == null &&
                      !c.caseError
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          copy.t(
                            c.loading
                                ? SupportText.loading
                                : c.conversationId == null
                                ? SupportText.welcome
                                : SupportText.noMessages,
                          ),
                          textAlign: TextAlign.center,
                          style: SupportType.label.copyWith(color: p.muted),
                        ),
                      ),
                    )
                  : Align(
                      alignment: Alignment.topCenter,
                      child: ListView.builder(
                        controller: _scroll,
                        reverse: true,
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        itemCount: thread.length,
                        itemBuilder: (_, index) =>
                            thread[thread.length - 1 - index](),
                      ),
                    ),
            ),
            if (!_bottom)
              TextButton.icon(
                onPressed: _latest,
                icon: SupportIcon(
                  SupportIconGlyph.arrowDown,
                  size: 18,
                  color: p.fg2,
                ),
                label: Text(copy.t(SupportText.latest)),
              ),
            if (c.conversation?.state == 'resolved')
              SupportFeedback(text: copy.t(SupportText.resolved)),
            if (c.conversation?.waitingForPerson ?? false)
              SupportWaitingStrip(
                conversation: c.conversation!,
                availability: widget.availability,
                copy: copy,
              ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * .55,
              ),
              child: SingleChildScrollView(
                child: SupportComposer(
                  key: ObjectKey(c),
                  controller: c,
                  copy: copy,
                  onCreated: (id) {
                    _latest();
                    widget.onCreated?.call(id);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    final commands = widget.commands;
    if (commands != null && commands._latest == _latest) {
      commands
        .._reload = null
        .._latest = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_changed);
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }
}
