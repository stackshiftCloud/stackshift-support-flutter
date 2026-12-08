import 'dart:async';
import 'package:flutter/material.dart';
import 'call_controller.dart';
import 'call_view.dart';
import 'client.dart';
import 'conversation_tile.dart';
import 'conversation_view.dart';
import 'copy.dart';
import 'models.dart';
import 'realtime.dart';
import 'support_icon.dart';
import 'help_view.dart';
import 'home_view.dart';
import 'theme.dart';
import 'ui.dart';
import 'widgets.dart';

class StackshiftMessengerView extends StatefulWidget {
  const StackshiftMessengerView({
    super.key,
    required this.client,
    this.languageCode,
    this.initialConversationId,
    this.onClose,
    this.brightness,
    this.accentColor,
    this.conversationActionBuilder,
    this.conversationStripBuilder,
  });
  final StackshiftSupportClient client;
  final String? languageCode, initialConversationId;
  final VoidCallback? onClose;
  final Brightness? brightness;
  final Color? accentColor;
  final Widget? Function(
    BuildContext context,
    String? conversationId,
  )? conversationActionBuilder,
      conversationStripBuilder;
  @override
  State<StackshiftMessengerView> createState() =>
      _StackshiftMessengerViewState();
}

class _StackshiftMessengerViewState extends State<StackshiftMessengerView>
    with WidgetsBindingObserver {
  List<SupportConversation> _items = [];
  String? _next, _selected;
  bool _new = false, _loading = false, _foreground = true, _reload = false;
  int _navigation = 0, _tab = 0;
  String? _initialMessage, _displayName;
  bool _helpFocus = false;
  SupportAvailability? _availability;
  final _navigator = GlobalKey<NavigatorState>();
  final _thread = SupportThreadCommands();
  int _epoch = 0, _unread = 0, _request = 0;
  Object? _error;
  SupportRealtimeSubscription? _subscription;
  SupportCallController? _calls;
  bool _callPage = false;
  @override
  void initState() {
    super.initState();
    _attachCalls();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _selected =
        widget.client.requestedConversationId ?? widget.initialConversationId;
    _navigation = widget.client.navigationVersion;
    _epoch = widget.client.generation;
    widget.client.addListener(_sessionChanged);
    widget.client.locale = supportLanguage(
      widget.languageCode ??
          WidgetsBinding.instance.platformDispatcher.locale.toLanguageTag(),
    );
    unawaited(_load());
    _loadContext();
    _syncRealtime();
  }

  void _attachCalls() {
    final client = widget.client;
    _calls = client.callMedia == null ? null : SupportCallController(client);
    _calls?.addListener(_callsChanged);
    client.callRequests.addListener(_callRequested);
    if (client.callRequests.value != null) unawaited(_callRequested());
  }

  void _detachCalls(StackshiftSupportClient client) {
    client.callRequests.removeListener(_callRequested);
    _calls?.removeListener(_callsChanged);
    _calls?.dispose();
    _calls = null;
    _callPage = false;
  }

  void _callsChanged() {
    final calls = _calls;
    final page = calls != null && calls.presented && !calls.showStartSheet;
    if (page != _callPage && mounted) setState(() => _callPage = page);
  }

  Future<void> _callRequested() async {
    final client = widget.client, calls = _calls;
    final id = client.callRequests.value;
    if (id == null || calls == null) return;
    final call = await calls.openCall(id);
    if (call != null && mounted && widget.client == client) {
      setState(() {
        _selected = call.conversationId;
        _new = false;
        _initialMessage = null;
      });
      await calls.join(id);
    }
    client.callRequests.consume(id);
  }

  void _loadContext() {
    final client = widget.client, epoch = client.generation;
    unawaited(client.loadBranding().then((_) {}, onError: (Object _) {}));
    if (!client.isAuthenticated) return;
    bool current() =>
        mounted && widget.client == client && client.generation == epoch;
    unawaited(
      client.availability().then((value) {
        if (current()) setState(() => _availability = value);
      }, onError: (Object _) {}),
    );
    unawaited(
      client.profile().then((value) {
        if (current()) setState(() => _displayName = value.displayName);
      }, onError: (Object _) {}),
    );
  }

  void _syncRealtime() {
    _subscription?.cancel();
    _subscription = _foreground
        ? widget.client.realtime.subscribe(
            onEvent: (action) {
              if (action.changesConversationList) _refresh();
            },
            onPoll: _refresh,
          )
        : null;
  }

  void _refresh() => _loading ? _reload = true : unawaited(_load());

  @override
  void didUpdateWidget(covariant StackshiftMessengerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      oldWidget.client.removeListener(_sessionChanged);
      widget.client.addListener(_sessionChanged);
      _detachCalls(oldWidget.client);
      _attachCalls();
      _reset();
      _epoch = widget.client.generation;
      unawaited(_load());
      _loadContext();
      _syncRealtime();
    }
    if (oldWidget.initialConversationId != widget.initialConversationId) {
      _selected = widget.initialConversationId;
      _new = false;
    }
  }

  void _reset() {
    _request++;
    _items = [];
    _next = null;
    _selected = null;
    _new = false;
    _loading = false;
    _unread = 0;
    _error = null;
    _reload = false;
    _initialMessage = null;
    _availability = null;
    _displayName = null;
  }

  void _sessionChanged() {
    if (!mounted) return;
    if (_epoch != widget.client.generation) {
      _reset();
      _epoch = widget.client.generation;
      if (widget.client.isAuthenticated) _loadContext();
    }
    if (_navigation != widget.client.navigationVersion &&
        widget.client.requestedConversationId != null) {
      _navigation = widget.client.navigationVersion;
      _selected = widget.client.requestedConversationId;
      _new = false;
    }
    setState(() {});
    if (widget.client.isAuthenticated && _foreground) unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground != _foreground) {
      _foreground = foreground;
      _syncRealtime();
    }
    if (_foreground) {
      unawaited(_load());
      _loadContext();
    }
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || !widget.client.isAuthenticated || (more && _next == null))
      return;
    final client = widget.client,
        epoch = client.generation,
        request = ++_request;
    setState(() => _loading = true);
    bool current() =>
        mounted &&
        widget.client == client &&
        client.generation == epoch &&
        request == _request;
    try {
      final page = more
          ? await client.conversationPage(cursor: _next)
          : await client.retainedConversations(
              _items.isEmpty ? null : _items.last.id,
            );
      if (!current()) return;
      setState(() {
        final byId = {
          if (more)
            for (final item in _items) item.id: item,
          for (final item in page.items) item.id: item,
        };
        _items = byId.values.toList();
        _next = page.nextCursor;
        _unread = page.totalUnreadCount;
        _error = null;
      });
    } catch (error) {
      if (current()) setState(() => _error = error);
    } finally {
      if (current()) setState(() => _loading = false);
      if (current() && _reload) {
        _reload = false;
        unawaited(_load());
      }
    }
  }

  bool get _inConversation => _selected != null || _new;

  void _back() {
    if (_callPage) return _calls?.minimise();
    if (!_inConversation) return;
    setState(() {
      _selected = null;
      _new = false;
      _initialMessage = null;
      _tab = _tab == 0 ? 0 : 1;
    });
    unawaited(_load());
  }

  void _startNew([String? message]) => setState(() {
    _selected = null;
    _new = true;
    _initialMessage = message;
  });

  void _open(String id) => setState(() {
    _selected = id;
    _new = false;
    _initialMessage = null;
  });

  @override
  Widget build(BuildContext context) => SupportTheme(
    client: widget.client,
    brightness: widget.brightness,
    accentColor: widget.accentColor,
    child: SupportLocale(languageCode: widget.languageCode, builder: _build),
  );

  Widget _build(BuildContext context) {
    final copy = SupportCopy.of(context, widget.languageCode);
    widget.client.locale = copy.language;
    final p = SupportPalette.of(context);
    if (!widget.client.isAuthenticated) {
      return Scaffold(
        body: Center(child: SupportFeedback(text: copy.t(SupportText.expired))),
      );
    }
    return PopScope(
      canPop: !_inConversation && !_callPage,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_inConversation && !_callPage) {
          unawaited(_navigator.currentState?.maybePop());
        } else {
          _back();
        }
      },
      child: ColoredBox(
        color: p.bg,
        child: Navigator(
          key: _navigator,
          pages: [
            MaterialPage(
              key: const ValueKey('tabs'),
              child: Builder(builder: (context) => _tabs(context, copy)),
            ),
            if (_inConversation)
              MaterialPage(
                key: const ValueKey('conversation'),
                child: Builder(
                  builder: (context) => _conversation(context, copy),
                ),
              ),
            if (_inConversation && _callPage && _calls != null)
              MaterialPage(
                key: const ValueKey('call'),
                child: SupportCallPage(
                  controller: _calls!,
                  brand: _brand(copy),
                  language: widget.languageCode,
                ),
              ),
          ],
          onDidRemovePage: (page) {
            if (page.key == const ValueKey('call')) {
              _calls?.minimise();
            } else if (page.key == const ValueKey('conversation')) {
              _back();
            }
          },
        ),
      ),
    );
  }

  SupportConversation? get _recent => _items
      .where((item) => item.state != 'resolved' && item.state != 'closed')
      .firstOrNull;

  String _brand(SupportCopy copy) =>
      widget.client.branding.value?.brandName ?? copy.t(SupportText.support);

  Widget? _strip(BuildContext context) {
    final host = widget.conversationStripBuilder?.call(context, _selected);
    final calls = _calls;
    if (calls == null) return host;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SupportCallStrip(
          controller: calls,
          conversationId: _selected,
          language: widget.languageCode,
        ),
        ?host,
      ],
    );
  }

  Widget? _close(SupportCopy copy, Color color, double size) =>
      widget.onClose == null
      ? null
      : IconButton(
          tooltip: copy.t(SupportText.close),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: widget.onClose,
          icon: SupportIcon(SupportIconGlyph.close, size: size, color: color),
        );

  Widget _tabs(BuildContext context, SupportCopy copy) {
    final p = SupportPalette.of(context);
    final close = _tab == 0
        ? _close(copy, p.muted, 18)
        : _close(copy, p.fg, 22);
    final brand =
        widget.client.branding.value?.brandName ?? copy.t(SupportText.support);
    final appBar = switch (_tab) {
      0 => AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        titleSpacing: 16,
        title: Row(
          children: [
            SupportBrandMark(client: widget.client, size: 32, radius: 9),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                brand,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: p.fg,
                ),
              ),
            ),
          ],
        ),
        actions: [?close, const SizedBox(width: 8)],
      ),
      _ => AppBar(
        automaticallyImplyLeading: false,
        leading: close,
        titleSpacing: close == null ? 16 : 0,
        title: Text(
          copy.t(_tab == 1 ? SupportText.messages : SupportText.help),
          style: SupportType.greeting.copyWith(
            color: p.fg,
            fontSize: 22,
            fontWeight: FontWeight.w400,
            letterSpacing: 0,
          ),
        ),
      ),
    };
    final body = switch (_tab) {
      0 => SupportHomeView(
        client: widget.client,
        copy: copy,
        availability: _availability,
        displayName: _displayName,
        recent: _recent,
        onAsk: _startNew,
        onOpen: _open,
        onSearch: () => setState(() {
          _tab = 2;
          _helpFocus = true;
        }),
      ),
      1 => _messages(context, copy),
      _ => SupportHelpView(
        client: widget.client,
        copy: copy,
        autofocus: _helpFocus,
      ),
    };
    return Scaffold(
      appBar: appBar,
      body: body,
      floatingActionButton: _tab == 1 && _items.isNotEmpty
          ? FloatingActionButton.extended(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: _startNew,
              icon: SupportIcon(
                SupportIconGlyph.compose,
                size: 22,
                color: p.onAccent,
              ),
              label: Text(copy.t(SupportText.askQuestion)),
            )
          : null,
      bottomNavigationBar: ColoredBox(
        color: p.surface,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (index) => setState(() {
                _tab = index;
                _helpFocus = false;
                if (index == 1) unawaited(_load());
              }),
              destinations: [
                NavigationDestination(
                  icon: const SupportIcon(SupportIconGlyph.home, size: 22),
                  label: copy.t(SupportText.home),
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: _unread > 0,
                    offset: Offset(
                      Directionality.of(context) == TextDirection.ltr
                          ? 26
                          : -26,
                      -8,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 10,
                      height: 16 / 10,
                      fontWeight: FontWeight.w700,
                    ),
                    label: Text('$_unread'),
                    child: const SupportIcon(
                      SupportIconGlyph.messages,
                      size: 22,
                    ),
                  ),
                  label: copy.t(SupportText.messages),
                ),
                NavigationDestination(
                  icon: const SupportIcon(SupportIconGlyph.help, size: 22),
                  label: copy.t(SupportText.help),
                ),
              ],
            ),
            SafeArea(
              top: false,
              child: SupportPoweredBy(
                client: widget.client,
                copy: copy,
                background: p.surface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _messages(BuildContext context, SupportCopy copy) {
    if (_items.isEmpty && _error != null && !_loading) {
      return SupportStateMessage(
        icon: SupportIconGlyph.error,
        danger: true,
        primary: false,
        title: copy.t(SupportText.loadFailed),
        body: copy.t(SupportText.loadFailedHint),
        action: copy.t(SupportText.retry),
        onAction: _load,
      );
    }
    if (_items.isEmpty && !_loading) {
      return SupportStateMessage(
        icon: SupportIconGlyph.messages,
        title: copy.t(SupportText.noConversations),
        body: copy.t(SupportText.noConversationsHint),
        action: copy.t(SupportText.askQuestion),
        onAction: _startNew,
      );
    }
    return Column(
      children: [
        if (_loading) const LinearProgressIndicator(),
        if (_error != null)
          SupportFeedback(
            text: copy.t(SupportText.loadError),
            action: copy.t(SupportText.retry),
            onAction: _load,
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: [
                for (final item in _items)
                  SupportConversationTile(
                    client: widget.client,
                    item: item,
                    copy: copy,
                    onTap: () => _open(item.id),
                  ),
                if (_next != null)
                  TextButton(
                    onPressed: _loading ? null : () => _load(more: true),
                    child: Text(copy.t(SupportText.loadMore)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _conversation(BuildContext context, SupportCopy copy) {
    final p = SupportPalette.of(context);
    final availability = _availability;
    final minutes = availability?.replyMinutes;
    final ai = availability?.aiAnswersNow ?? false;
    final team = minutes == null
        ? availability?.replyTimeLabel
        : copy.format(
            ai ? SupportText.teamInAbout : SupportText.teamInAboutStart,
            'n',
            '$minutes',
          );
    final subline = [
      if (ai) copy.t(SupportText.aiAnswersNow),
      ?team,
    ].join(' · ');
    final action = widget.conversationActionBuilder?.call(context, _selected);
    final calls = _calls, selected = _selected;
    final callButton = calls == null || selected == null
        ? null
        : SupportCallButton(
            controller: calls,
            conversationId: selected,
            brand: _brand(copy),
            language: widget.languageCode,
          );
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        leading: IconButton(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          tooltip: copy.t(SupportText.back),
          icon: SupportIcon(SupportIconGlyph.backArrow, size: 22, color: p.fg),
          onPressed: _back,
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            SupportBrandMark(
              client: widget.client,
              size: 36,
              radius: 18,
              ai: availability?.aiAnswersNow ?? false,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.client.branding.value?.brandName ??
                        copy.t(SupportText.support),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SupportType.title.copyWith(color: p.fg),
                  ),
                  if (subline.isNotEmpty)
                    Text(
                      subline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SupportType.meta.copyWith(color: p.muted),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ?callButton,
          ?action,
          PopupMenuButton<VoidCallback>(
            tooltip: copy.t(SupportText.more),
            constraints: const BoxConstraints(minWidth: 180),
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _thread.reload,
                child: Text(copy.t(SupportText.reload)),
              ),
              PopupMenuItem(
                value: _thread.latest,
                child: Text(copy.t(SupportText.latest)),
              ),
            ],
            child: SizedBox.square(
              dimension: 48,
              child: Center(
                child: SupportIcon(
                  SupportIconGlyph.moreVertical,
                  size: 22,
                  stroke: 3,
                  color: p.fg,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: StackshiftConversationView(
        key: ValueKey(_selected ?? 'new'),
        client: widget.client,
        conversationId: _selected,
        languageCode: widget.languageCode,
        initialMessage: _selected == null ? _initialMessage : null,
        availability: availability,
        commands: _thread,
        strip: _strip(context),
        onCreated: (id) {
          if (_selected != id) {
            setState(() {
              _selected = id;
              _new = false;
              _initialMessage = null;
            });
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    _detachCalls(widget.client);
    _subscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.client.removeListener(_sessionChanged);
    super.dispose();
  }
}
