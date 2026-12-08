import 'dart:async';
import 'package:flutter/material.dart';
import 'call_controller.dart';
import 'call_media.dart';
import 'call_copy.dart';
import 'call_models.dart';
import 'copy.dart';
import 'support_icon.dart';
import 'theme.dart';
import 'widgets.dart' show supportAvatarTints, supportTintIndex;

class SupportCallTokens {
  SupportCallTokens(SupportPalette p)
    : bg = p.bg,
      card = p.surface,
      raised = p.raised,
      inset = Color.lerp(p.bg, p.surface, 0.5)!,
      line = p.line,
      strong = p.strong,
      control = Color.lerp(p.strong, p.muted, 0.5)!,
      fg = p.fg,
      fg2 = p.fg2,
      muted = p.muted,
      success = p.success,
      successSoft = p.success.withValues(alpha: 0.12),
      warning = p.warning,
      warningSoft = p.warningSoft,
      danger = p.danger,
      dangerSoft = p.danger.withValues(alpha: 0.12),
      dangerSolid = p.brightness == Brightness.dark
          ? const Color(0xFFD6334D)
          : p.danger,
      infoSoft = p.brightness == Brightness.dark
          ? const Color(0xFF172438)
          : const Color(0xFFE8F0FE),
      primary = p.accent,
      onPrimary = p.onAccent,
      primaryText = p.accentText,
      ring = p.brightness == Brightness.dark
          ? const Color(0x80FFFFFF)
          : const Color(0x801C1B22);
  final Color bg, card, raised, inset, line, strong, control;
  final Color fg, fg2, muted, success, successSoft, warning, warningSoft;
  final Color danger, dangerSoft, dangerSolid, infoSoft;
  final Color primary, onPrimary, primaryText, ring;
  static SupportCallTokens of(BuildContext context) =>
      SupportCallTokens(SupportPalette.of(context));

  TextStyle get body => TextStyle(fontSize: 14, height: 22 / 14, color: fg2);
  TextStyle get small => TextStyle(fontSize: 13, height: 20 / 13, color: fg2);
  TextStyle get cap => TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    color: muted,
  );
  TextStyle disp(double size, double line) => TextStyle(
    fontSize: size,
    height: line / size,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.01 * size,
    color: fg,
  );
}

enum SupportCallButtonKind { primary, secondary, danger, ghost }

class SupportCallBoardButton extends StatelessWidget {
  const SupportCallBoardButton({
    super.key,
    required this.kind,
    required this.onPressed,
    this.label,
    this.icon,
    this.height = 44,
    this.width,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.fontSize = 14,
    this.radius,
    this.foreground,
    this.semanticLabel,
    this.selected,
  });
  final SupportCallButtonKind kind;
  final VoidCallback? onPressed;
  final String? label, semanticLabel;
  final SupportIconGlyph? icon;
  final double height, fontSize;
  final double? width, radius;
  final EdgeInsetsGeometry padding;
  final Color? foreground;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final t = SupportCallTokens.of(context);
    final (background, fg, border) = switch (kind) {
      SupportCallButtonKind.primary => (t.primary, t.onPrimary, null),
      SupportCallButtonKind.secondary => (t.raised, t.fg, t.strong),
      SupportCallButtonKind.danger => (t.dangerSolid, const Color(0xFFFFFFFF), null),
      SupportCallButtonKind.ghost => (const Color(0x00000000), t.muted, null),
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        radius ??
            switch (kind) {
              SupportCallButtonKind.danger => 999,
              SupportCallButtonKind.ghost => 8,
              _ => 10,
            },
      ),
      side: border == null ? BorderSide.none : BorderSide(color: border),
    );
    final color = foreground ?? fg;
    final text = label == null
        ? null
        : Text(
            label!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              height: 1.2,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          );
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Tooltip(
        message: semanticLabel ?? '',
        triggerMode: semanticLabel == null
            ? TooltipTriggerMode.manual
            : TooltipTriggerMode.longPress,
        child: Opacity(
          opacity: onPressed == null ? 0.4 : 1,
          child: Material(
            color: background,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox(
                height: height,
                width: width,
                child: Padding(
                  padding: width == null ? padding : EdgeInsets.zero,
                  child: Row(
                    mainAxisSize: width == null
                        ? MainAxisSize.min
                        : MainAxisSize.max,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null)
                        SupportIcon(
                          icon!,
                          size: label == null ? 20 : 18,
                          stroke: icon == SupportIconGlyph.callEnd ? 2 : 1.75,
                          color: color,
                        ),
                      if (icon != null && text != null) const SizedBox(width: 8),
                      ?text,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.on = false,
  });
  final SupportIconGlyph icon;
  final String label;
  final VoidCallback? onPressed;
  final bool on;
  @override
  Widget build(BuildContext context) {
    final t = SupportCallTokens.of(context);
    return Semantics(
      button: true,
      toggled: on,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Opacity(
          opacity: onPressed == null ? 0.4 : 1,
          child: Material(
            color: on ? t.fg : t.raised,
            shape: CircleBorder(side: BorderSide(color: on ? t.fg : t.strong)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox(
                width: 48,
                height: 48,
                child: SupportIcon(
                  icon,
                  size: 20,
                  stroke: 1.75,
                  color: on ? t.bg : t.fg,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 6,
    height: 6,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _Bars extends StatelessWidget {
  const _Bars({this.heights = const [6, 12, 16, 9, 5], this.color});
  final List<double> heights;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final t = SupportCallTokens.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        height: 16,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < heights.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Container(
                width: 3,
                height: heights[i],
                decoration: BoxDecoration(
                  color: color ?? t.fg2,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(
    this.label, {
    this.height = 24,
    this.fontSize = 12,
    this.background,
    this.foreground,
    this.border,
    this.icon,
  });
  final String label;
  final double height, fontSize;
  final Color? background, foreground, border;
  final SupportIconGlyph? icon;
  @override
  Widget build(BuildContext context) {
    final t = SupportCallTokens.of(context);
    final fg = foreground ?? t.fg2;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: background ?? t.raised,
        borderRadius: BorderRadius.circular(999),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            SupportIcon(icon!, size: 14, color: fg),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                height: 1.2,
                fontWeight: FontWeight.w500,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Ticker extends StatefulWidget {
  const _Ticker({required this.builder});
  final WidgetBuilder builder;
  @override
  State<_Ticker> createState() => _TickerState();
}

class _TickerState extends State<_Ticker> {
  late final Timer _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

String _elapsed(SupportCall call) {
  final from = call.connectedAt ?? call.startedAt;
  return from == null
      ? supportCallClock(Duration(seconds: call.durationSeconds))
      : supportCallClock(DateTime.now().difference(from));
}

String _firstName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.isEmpty || parts.first.isEmpty ? name : parts.first;
}

class SupportCallButton extends StatefulWidget {
  const SupportCallButton({
    super.key,
    required this.controller,
    required this.conversationId,
    required this.brand,
    this.language,
  });
  final SupportCallController controller;
  final String conversationId, brand;
  final String? language;
  @override
  State<SupportCallButton> createState() => _SupportCallButtonState();
}

class _SupportCallButtonState extends State<SupportCallButton> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.prepare(widget.conversationId));
  }

  @override
  void didUpdateWidget(covariant SupportCallButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversationId != widget.conversationId ||
        oldWidget.controller != widget.controller) {
      unawaited(widget.controller.prepare(widget.conversationId));
    }
  }

  Future<void> _pressed() async {
    final c = widget.controller;
    if (c.liveIn(widget.conversationId)) return c.restore();
    c.openStart();
    if (!c.showStartSheet) return;
    await showSupportCallStartSheet(
      context,
      controller: c,
      brand: widget.brand,
      language: widget.language,
    );
    if (c.showStartSheet) c.dismiss();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final c = widget.controller;
      if (!c.buttonVisible && !c.liveIn(widget.conversationId)) {
        return const SizedBox.shrink();
      }
      final t = SupportCallTokens.of(context);
      final copy = SupportCallCopy(
        widget.language ?? Localizations.localeOf(context).toLanguageTag(),
      );
      final live = c.liveIn(widget.conversationId);
      final label = copy.t(
        live ? SupportCallText.returnToCall : SupportCallText.startCall,
      );
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: Material(
            color: t.raised,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _pressed,
              child: SizedBox(
                width: 48,
                height: 48,
                child: SupportIcon(
                  SupportIconGlyph.phone,
                  size: 20,
                  color: live ? t.success : t.fg,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

Future<void> showSupportCallStartSheet(
  BuildContext context, {
  required SupportCallController controller,
  required String brand,
  String? language,
}) {
  final t = SupportCallTokens.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: false,
    isScrollControlled: true,
    backgroundColor: t.card,
    barrierColor: const Color(0x80000000),
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: t.strong),
    ),
    builder: (context) => _StartSheet(
      controller: controller,
      brand: brand,
      copy: SupportCallCopy(
        language ?? Localizations.localeOf(context).toLanguageTag(),
      ),
    ),
  );
}

class _StartSheet extends StatelessWidget {
  const _StartSheet({
    required this.controller,
    required this.brand,
    required this.copy,
  });
  final SupportCallController controller;
  final String brand;
  final SupportCallCopy copy;
  @override
  Widget build(BuildContext context) {
    final t = SupportCallTokens.of(context);
    final a = controller.availability;
    Widget row(SupportIconGlyph icon, String text) => Row(
      children: [
        SupportIcon(icon, size: 16, color: t.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 13, height: 22 / 13, color: t.muted),
          ),
        ),
      ],
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                copy.f(SupportCallText.callBrand, {'brand': brand}),
                style: t.disp(18, 26),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              a?.answeredBy == 'team'
                  ? copy.f(SupportCallText.answeredByTeam, {
                      'seconds': a?.ringSeconds ?? 45,
                    })
                  : copy.f(SupportCallText.answeredByAi, {'brand': brand}),
              style: t.body,
            ),
            const SizedBox(height: 14),
            if (a?.openUntilLabel != null) ...[
              row(SupportIconGlyph.clock, a!.openUntilLabel!),
              const SizedBox(height: 8),
            ],
            row(SupportIconGlyph.mic, copy.t(SupportCallText.voiceOnly)),
            const SizedBox(height: 8),
            row(
              SupportIconGlyph.record,
              a?.recordingEnabled == true
                  ? copy.f(SupportCallText.recordedFor, {
                      'days': a!.retentionDays,
                    })
                  : copy.t(SupportCallText.notRecorded),
            ),
            const SizedBox(height: 14),
            SupportCallBoardButton(
              kind: SupportCallButtonKind.primary,
              icon: SupportIconGlyph.phone,
              label: copy.t(SupportCallText.startVoiceCall),
              onPressed: () {
                Navigator.of(context).pop();
                unawaited(controller.start());
              },
            ),
            const SizedBox(height: 14),
            SupportCallBoardButton(
              kind: SupportCallButtonKind.secondary,
              label: copy.t(SupportCallText.keepChatting),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class SupportCallStrip extends StatelessWidget {
  const SupportCallStrip({
    super.key,
    required this.controller,
    required this.conversationId,
    this.language,
  });
  final SupportCallController controller;
  final String? conversationId, language;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final call = controller.call;
      if (!controller.minimised ||
          call == null ||
          call.conversationId != conversationId) {
        return const SizedBox.shrink();
      }
      final t = SupportCallTokens.of(context);
      final copy = SupportCallCopy(
        language ?? Localizations.localeOf(context).toLanguageTag(),
      );
      final person = call.person;
      final speaking = controller.levels.values.any((value) => value > 0.1);
      final title = person == null
          ? copy.t(SupportCallText.onCall)
          : copy.f(SupportCallText.onCallWith, {
              'name': _firstName(person.displayName),
            });
      return Semantics(
        container: true,
        label: copy.t(SupportCallText.callInProgress),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: t.card,
            border: Border(bottom: BorderSide(color: t.line)),
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: person == null ? t.raised : _tint(person).$1,
                    shape: BoxShape.circle,
                  ),
                  child: person == null
                      ? SupportIcon(SupportIconGlyph.bot, size: 16, color: t.fg)
                      : Text(
                          person.initials,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _tint(person).$2,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: controller.restore,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 18 / 13,
                                  fontWeight: FontWeight.w600,
                                  color: t.fg,
                                ),
                              ),
                            ),
                            if (speaking) ...[
                              const SizedBox(width: 8),
                              const _Bars(heights: [5, 10, 14, 8]),
                            ],
                          ],
                        ),
                        _Ticker(
                          builder: (context) => Text(
                            '${_elapsed(call)} · ${copy.t(SupportCallText.tapToOpen)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.cap,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SupportCallBoardButton(
                kind: SupportCallButtonKind.ghost,
                icon: controller.muted ? SupportIconGlyph.micOff : SupportIconGlyph.mic,
                width: 44,
                height: 44,
                foreground: t.fg,
                selected: controller.muted,
                semanticLabel: copy.t(
                  controller.muted
                      ? SupportCallText.unmute
                      : SupportCallText.mute,
                ),
                onPressed: controller.toggleMute,
              ),
              const SizedBox(width: 10),
              SupportCallBoardButton(
                kind: SupportCallButtonKind.danger,
                icon: SupportIconGlyph.callEnd,
                width: 44,
                height: 36,
                semanticLabel: copy.t(SupportCallText.endCall),
                onPressed: () => unawaited(controller.end()),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class SupportCallPage extends StatelessWidget {
  const SupportCallPage({
    super.key,
    required this.controller,
    required this.brand,
    this.language,
  });
  final SupportCallController controller;
  final String brand;
  final String? language;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final t = SupportCallTokens.of(context);
      final copy = SupportCallCopy(
        language ?? Localizations.localeOf(context).toLanguageTag(),
      );
      final view = _CallScreen(controller, brand, copy, t);
      return Scaffold(
        backgroundColor: t.bg,
        body: SafeArea(
          child: DefaultTextStyle.merge(
            style: t.body,
            child: Column(
              children: [
                view.header(context),
                Expanded(child: view.body(context)),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _CallScreen {
  _CallScreen(this.c, this.brand, this.copy, this.t);
  final SupportCallController c;
  final String brand;
  final SupportCallCopy copy;
  final SupportCallTokens t;
  SupportCall? get call => c.call;
  SupportCallPhase get phase => c.phase;
  bool get inCall => const {
    SupportCallPhase.connecting,
    SupportCallPhase.ai,
    SupportCallPhase.ringingPerson,
    SupportCallPhase.person,
    SupportCallPhase.reconnecting,
  }.contains(phase);

  Widget header(BuildContext context) {
    final current = call;
    final (Color? dot, String status) = switch (phase) {
      SupportCallPhase.connecting => (
        t.warning,
        copy.t(SupportCallText.connecting),
      ),
      SupportCallPhase.reconnecting => (
        t.warning,
        '${copy.t(SupportCallText.reconnecting)} · ${_elapsed(current!)}',
      ),
      SupportCallPhase.ai ||
      SupportCallPhase.ringingPerson ||
      SupportCallPhase.person => (
        t.success,
        '${current!.person == null ? copy.t(SupportCallText.onCall) : copy.f(SupportCallText.onCallWith, {'name': _firstName(current.person!.displayName)})} · ${_elapsed(current)}',
      ),
      SupportCallPhase.ended ||
      SupportCallPhase.dropped => (null, copy.t(SupportCallText.callEnded)),
      SupportCallPhase.callbackOffer => (
        null,
        copy.t(SupportCallText.nobodyFree),
      ),
      SupportCallPhase.callbackBooked => (
        null,
        copy.t(SupportCallText.callbackBooked),
      ),
      SupportCallPhase.closed => (null, copy.t(SupportCallText.callsClosed)),
      _ => (null, ''),
    };
    final back = phase != SupportCallPhase.reconnecting;
    final backLabel = copy.t(
      c.live ? SupportCallText.minimise : SupportCallText.backToChat,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.line)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: back
                ? SupportCallBoardButton(
                    kind: SupportCallButtonKind.ghost,
                    icon: SupportIconGlyph.back,
                    width: 44,
                    height: 44,
                    semanticLabel: backLabel,
                    onPressed: c.minimise,
                  )
                : null,
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    brand,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      height: 22 / 14,
                      fontWeight: FontWeight.w600,
                      color: t.fg,
                    ),
                  ),
                  if (status.isNotEmpty)
                    _Ticker(
                      builder: (context) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (dot != null) ...[
                            _Dot(dot),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              _status(status),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.cap,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 44, height: 44),
        ],
      ),
    );
  }

  String _status(String fallback) {
    final current = call;
    if (current == null || !inCall) return fallback;
    return switch (phase) {
      SupportCallPhase.reconnecting =>
        '${copy.t(SupportCallText.reconnecting)} · ${_elapsed(current)}',
      SupportCallPhase.connecting => fallback,
      _ =>
        '${current.person == null ? copy.t(SupportCallText.onCall) : copy.f(SupportCallText.onCallWith, {'name': _firstName(current.person!.displayName)})} · ${_elapsed(current)}',
    };
  }

  Widget body(BuildContext context) {
    if (inCall && c.silenceSeconds != null) return _silence();
    return switch (phase) {
      SupportCallPhase.start => const SizedBox.shrink(),
      SupportCallPhase.recordingNotice => _notice(
        icon: SupportIconGlyph.record,
        iconBackground: t.dangerSoft,
        iconColor: t.danger,
        title: copy.t(SupportCallText.recordingTitle),
        body: copy.f(SupportCallText.recordingBody, {
          'brand': brand,
          'days': c.availability?.retentionDays ?? 0,
        }),
        secondary: copy.t(SupportCallText.chatInstead),
        onSecondary: c.dismiss,
        primary: copy.t(SupportCallText.continueCall),
        onPrimary: () => unawaited(c.start(recordingAccepted: true)),
      ),
      SupportCallPhase.closed => _notice(
        icon: SupportIconGlyph.moon,
        title: copy.t(SupportCallText.closedTitle),
        body: [
          if (c.availability?.hoursLabel != null)
            copy.f(SupportCallText.closedHours, {
              'hours': c.availability!.hoursLabel!,
            }),
          copy.t(
            c.availability?.canBookCallback == true
                ? SupportCallText.closedBody
                : SupportCallText.closedChatOnly,
          ),
        ].join(' '),
        secondary: c.availability?.canBookCallback == true
            ? copy.t(SupportCallText.bookCall)
            : null,
        onSecondary: c.openCallback,
        primary: copy.t(SupportCallText.chatNow),
        onPrimary: c.dismiss,
      ),
      SupportCallPhase.signIn => _notice(
        icon: SupportIconGlyph.lock,
        title: copy.t(SupportCallText.signInTitle),
        body: copy.f(SupportCallText.signInBody, {'brand': brand}),
        primary: copy.t(SupportCallText.keepChatting),
        onPrimary: c.dismiss,
      ),
      SupportCallPhase.rateLimited => _notice(
        icon: SupportIconGlyph.lock,
        title: copy.t(SupportCallText.rateLimitedTitle),
        body: copy.f(SupportCallText.rateLimitedBody, {
          'wait': copy.wait(c.retryAfterSeconds ?? 60),
        }),
        primary: copy.t(SupportCallText.keepChatting),
        onPrimary: c.dismiss,
      ),
      SupportCallPhase.micBlocked => _notice(
        icon: SupportIconGlyph.micOff,
        iconBackground: t.dangerSoft,
        iconColor: t.danger,
        title: copy.t(SupportCallText.micBlockedTitle),
        steps: [
          copy.t(SupportCallText.micStepSettings),
          copy.t(SupportCallText.micStepAllow),
          copy.t(SupportCallText.micStepReturn),
        ],
        secondary: copy.t(SupportCallText.typeInstead),
        onSecondary: () => unawaited(c.end('switched_to_chat')),
        primary: copy.t(SupportCallText.tryAgain),
        onPrimary: () => unawaited(c.retry()),
      ),
      SupportCallPhase.failed => _notice(
        icon: SupportIconGlyph.offline,
        iconBackground: t.warningSoft,
        iconColor: t.warning,
        title: copy.t(SupportCallText.failedTitle),
        body: copy.t(SupportCallText.failedBody),
        secondary: copy.t(SupportCallText.typeInstead),
        onSecondary: () => unawaited(c.end('switched_to_chat')),
        primary: copy.t(SupportCallText.tryAgain),
        onPrimary: () => unawaited(c.retry()),
      ),
      SupportCallPhase.activeElsewhere => _notice(
        icon: SupportIconGlyph.window,
        title: copy.t(SupportCallText.elsewhereTitle),
        body: copy.t(SupportCallText.elsewhereBody),
        secondary: copy.t(SupportCallText.stayInChat),
        onSecondary: c.dismiss,
        primary: copy.t(SupportCallText.moveHere),
        onPrimary: c.busy ? null : () => unawaited(c.moveHere()),
      ),
      SupportCallPhase.connecting => _connecting(context),
      SupportCallPhase.ai ||
      SupportCallPhase.ringingPerson ||
      SupportCallPhase.person => _inCall(),
      SupportCallPhase.reconnecting => _reconnecting(),
      SupportCallPhase.ended => _ended(),
      SupportCallPhase.dropped => _dropped(),
      SupportCallPhase.callbackOffer ||
      SupportCallPhase.callbackBooked => _CallbackView(c, copy),
    };
  }

  Widget _bottom(List<Widget> children, {bool row = false}) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: t.line)),
    ),
    child: row
        ? Row(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: children[i]),
              ],
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                children[i],
              ],
            ],
          ),
  );

  Widget _circle(
    SupportIconGlyph icon,
    double size, {
    Color? background,
    Color? color,
    double iconSize = 24,
  }) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? t.raised,
        shape: BoxShape.circle,
      ),
      child: SupportIcon(icon, size: iconSize, color: color ?? t.fg2),
    ),
  );

  Widget _notice({
    required SupportIconGlyph icon,
    Color? iconBackground,
    Color? iconColor,
    required String title,
    String? body,
    List<String> steps = const [],
    Widget? extra,
    String? secondary,
    VoidCallback? onSecondary,
    required String primary,
    required VoidCallback? onPrimary,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _circle(
                icon,
                52,
                background: iconBackground,
                color: iconColor,
              ),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(title, style: t.disp(17, 24)),
              ),
              if (body != null) ...[
                const SizedBox(height: 12),
                Text(body, style: t.small),
              ],
              if (steps.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (var i = 0; i < steps.length; i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 18,
                          child: Text('${i + 1}.', style: t.small),
                        ),
                        Expanded(child: Text(steps[i], style: t.small)),
                      ],
                    ),
                  ),
              ],
              if (extra != null) ...[const SizedBox(height: 12), extra],
            ],
          ),
        ),
      ),
      _bottom(row: secondary != null, [
        if (secondary != null)
          SupportCallBoardButton(
            kind: SupportCallButtonKind.secondary,
            label: secondary,
            onPressed: onSecondary,
          ),
        SupportCallBoardButton(
          kind: SupportCallButtonKind.primary,
          label: primary,
          onPressed: onPrimary,
        ),
      ]),
    ],
  );

  Widget _silence() {
    final seconds = '${c.silenceSeconds} s';
    final text = copy.f(SupportCallText.stillThereBody, {
      'seconds': c.silenceSeconds ?? 0,
    });
    final at = text.indexOf(seconds);
    return Semantics(
      liveRegion: true,
      child: _notice(
        icon: SupportIconGlyph.help,
        iconBackground: t.warningSoft,
        iconColor: t.warning,
        title: copy.t(SupportCallText.stillThereTitle),
        extra: Text.rich(
          TextSpan(
            style: t.small,
            children: at < 0
                ? [TextSpan(text: text)]
                : [
                    TextSpan(text: text.substring(0, at)),
                    TextSpan(
                      text: seconds,
                      style: TextStyle(
                        color: t.fg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextSpan(text: text.substring(at + seconds.length)),
                  ],
          ),
        ),
        secondary: copy.t(SupportCallText.endCall),
        onSecondary: () => unawaited(c.end()),
        primary: copy.t(SupportCallText.stayOnCall),
        onPrimary: () => unawaited(c.stillHere()),
      ),
    );
  }

  Widget _connecting(BuildContext context) {
    final devices = c.inputDevices;
    final current = devices
        .where((item) => item.id == c.inputDeviceId)
        .firstOrNull;
    final device = current ?? devices.firstOrNull;
    final lit = (c.inputLevel.clamp(0, 1) * 12).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: t.raised,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: t.strong, spreadRadius: 6),
                      BoxShadow(color: t.bg, spreadRadius: 4),
                    ],
                  ),
                  child: SupportIcon(SupportIconGlyph.bot, color: t.muted),
                ),
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    copy.f(SupportCallText.connectingTo, {'brand': brand}),
                    textAlign: TextAlign.center,
                    style: t.disp(18, 26),
                  ),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: Text(
                    copy.t(SupportCallText.audioOnly),
                    textAlign: TextAlign.center,
                    style: t.body.copyWith(color: t.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      copy.t(SupportCallText.yourMicrophone),
                      style: t.body.copyWith(
                        color: t.fg,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (devices.length > 1)
                    SupportCallBoardButton(
                      kind: SupportCallButtonKind.ghost,
                      label: copy.t(SupportCallText.change),
                      height: 32,
                      fontSize: 13,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      foreground: t.primaryText,
                      onPressed: () => _chooseDevice(context, devices),
                    ),
                ],
              ),
              if (device != null) ...[
                const SizedBox(height: 10),
                Text(device.label, style: t.cap),
              ],
              const SizedBox(height: 10),
              Semantics(
                label: copy.t(SupportCallText.micLevel),
                value: '${(c.inputLevel.clamp(0, 1) * 100).round()}',
                child: Row(
                  children: [
                    for (var i = 0; i < 12; i++) ...[
                      if (i > 0) const SizedBox(width: 3),
                      Expanded(
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: i < lit ? t.success : t.raised,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (c.inputLevel > 0.05) ...[
                const SizedBox(height: 10),
                Text(
                  copy.t(SupportCallText.weCanHearYou),
                  style: t.cap.copyWith(color: t.success),
                ),
              ],
            ],
          ),
        ),
        _bottom([
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _mute(),
              const SizedBox(width: 12),
              SupportCallBoardButton(
                kind: SupportCallButtonKind.danger,
                icon: SupportIconGlyph.callEnd,
                width: 64,
                height: 48,
                semanticLabel: copy.t(SupportCallText.cancelCall),
                onPressed: () => unawaited(c.end()),
              ),
            ],
          ),
        ]),
      ],
    );
  }

  Future<void> _chooseDevice(
    BuildContext context,
    List<SupportAudioDevice> devices,
  ) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: t.card,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              copy.t(SupportCallText.chooseMicrophone),
              style: t.disp(17, 24),
            ),
          ),
          for (final item in devices)
            ListTile(
              title: Text(item.label, style: t.body.copyWith(color: t.fg)),
              trailing: item.id == c.inputDeviceId
                  ? SupportIcon(SupportIconGlyph.check, color: t.success)
                  : null,
              onTap: () {
                c.setInputDevice(item.id);
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    ),
  );

  Widget _mute() => _RoundButton(
    icon: c.muted ? SupportIconGlyph.micOff : SupportIconGlyph.mic,
    label: copy.t(c.muted ? SupportCallText.unmute : SupportCallText.mute),
    on: c.muted,
    onPressed: c.toggleMute,
  );

  bool _speaking(bool Function(SupportCallParticipant) who) {
    final current = call;
    if (current == null) return false;
    return current.participants
        .where(who)
        .any((item) => (c.levels[item.id] ?? 0) > 0.1);
  }

  Widget _stage({double avatar = 84, double opacity = 1, bool speaking = true}) {
    final current = call!;
    final person = phase == SupportCallPhase.person ? current.person : null;
    final active =
        speaking &&
        _speaking(
          (item) => person == null ? item.kind == 'ai' : item.id == person.id,
        );
    final ringColor = person == null ? t.ring : t.success;
    return Opacity(
      opacity: opacity,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 28, 16, 20),
        decoration: BoxDecoration(
          border: opacity < 1
              ? null
              : Border(bottom: BorderSide(color: t.line)),
        ),
        child: Column(
          children: [
            Container(
              width: avatar,
              height: avatar,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: person == null ? t.raised : _tint(person).$1,
                shape: BoxShape.circle,
                boxShadow: active
                    ? [
                        BoxShadow(color: ringColor, spreadRadius: 6),
                        BoxShadow(color: t.bg, spreadRadius: 4),
                      ]
                    : null,
              ),
              child: person == null
                  ? SupportIcon(SupportIconGlyph.bot, size: 28, color: t.fg)
                  : Text(
                      person.initials,
                      style: TextStyle(
                        fontSize: avatar >= 84 ? 26 : 22,
                        fontWeight: FontWeight.w600,
                        color: _tint(person).$2,
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    person?.displayName ??
                        copy.f(SupportCallText.aiAssistantOf, {
                          'brand': brand,
                        }),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: 22 / 16,
                      fontWeight: FontWeight.w600,
                      color: t.fg,
                    ),
                  ),
                ),
                if (opacity == 1) ...[
                  const SizedBox(width: 8),
                  _Chip(
                    person == null
                        ? copy.t(SupportCallText.aiBadge)
                        : copy.f(SupportCallText.teamOf, {'brand': brand}),
                    height: 20,
                    fontSize: 11,
                  ),
                ],
              ],
            ),
            if (active) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Bars(
                    heights: person == null
                        ? const [6, 12, 16, 9, 5]
                        : const [8, 14, 10, 6],
                    color: person == null ? null : t.success,
                  ),
                  const SizedBox(width: 8),
                  Text(copy.t(SupportCallText.speaking), style: t.cap),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _speaker(SupportCallSegment segment) => switch (segment.speakerKind) {
    'contact' => copy.t(SupportCallText.you),
    'ai' => copy.t(SupportCallText.assistant),
    'system' => '',
    _ =>
      segment.speakerName.isEmpty
          ? copy.f(SupportCallText.teamOf, {'brand': brand})
          : _firstName(segment.speakerName),
  };

  Widget _captions({bool paused = false}) {
    final items = c.segments;
    return Semantics(
      container: true,
      liveRegion: !paused,
      label: copy.t(SupportCallText.liveTranscript),
      child: Opacity(
        opacity: paused ? 0.45 : 1,
        child: ListView.builder(
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final segment = items[items.length - 1 - index];
            final latest = index == 0;
            final text = segment.activity == null
                ? Text(
                    segment.text,
                    style: t.body.copyWith(
                      color: paused
                          ? t.muted
                          : latest
                          ? t.fg
                          : t.fg2,
                    ),
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: _Chip(
                      segment.activity!,
                      icon: SupportIconGlyph.check,
                      background: t.inset,
                      border: t.line,
                      foreground: t.muted,
                    ),
                  );
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 72,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        segment.activity == null ? _speaker(segment) : '',
                        style: t.cap,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: text),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _controls() {
    final current = call!;
    final shareAllowed =
        current.screenShareAllowed || current.screenShareActive || c.sharing;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.line)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _mute(),
              if (c.speakerAvailable) ...[
                const SizedBox(width: 12),
                _RoundButton(
                  icon: SupportIconGlyph.speaker,
                  label: copy.t(SupportCallText.speaker),
                  on: c.audioRoute == SupportAudioRoute.speaker,
                  onPressed: () => unawaited(c.toggleSpeaker()),
                ),
              ],
              if (shareAllowed) ...[
                const SizedBox(width: 12),
                _RoundButton(
                  icon: SupportIconGlyph.screenShare,
                  label: copy.t(
                    c.sharing
                        ? SupportCallText.stopSharing
                        : SupportCallText.shareScreen,
                  ),
                  on: c.sharing,
                  onPressed: () => unawaited(c.toggleShare()),
                ),
              ],
              const SizedBox(width: 12),
              _RoundButton(
                icon: SupportIconGlyph.captions,
                label: copy.t(
                  c.captions
                      ? SupportCallText.captionsOn
                      : SupportCallText.captionsOff,
                ),
                on: c.captions,
                onPressed: c.toggleCaptions,
              ),
              const SizedBox(width: 12),
              SupportCallBoardButton(
                kind: SupportCallButtonKind.danger,
                icon: SupportIconGlyph.callEnd,
                width: 48,
                height: 48,
                semanticLabel: copy.t(SupportCallText.endCall),
                onPressed: () => unawaited(c.end()),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (phase == SupportCallPhase.ai)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SupportCallBoardButton(
                  kind: SupportCallButtonKind.ghost,
                  label: copy.t(SupportCallText.talkToPerson),
                  height: 44,
                  fontSize: 13,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  onPressed: c.busy ? null : () => unawaited(c.handover()),
                ),
                _typeInstead(),
              ],
            )
          else
            _typeInstead(),
        ],
      ),
    );
  }

  Widget _typeInstead() => SupportCallBoardButton(
    kind: SupportCallButtonKind.ghost,
    label: copy.t(SupportCallText.typeInstead),
    height: 44,
    fontSize: 13,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    onPressed: () => unawaited(c.end('switched_to_chat')),
  );

  Widget _inCall() {
    final current = call!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (phase == SupportCallPhase.ringingPerson)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: t.infoSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Semantics(
              liveRegion: true,
              child: Text.rich(
                TextSpan(
                  style: t.small.copyWith(color: t.fg),
                  children: [
                    TextSpan(
                      text: '${copy.t(SupportCallText.bringingPerson)}. ',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextSpan(text: copy.t(SupportCallText.bringingPersonBody)),
                    if (current.ringAttempt != null &&
                        (current.ringMaxAttempts ?? 0) > 1)
                      TextSpan(
                        text:
                            ' ${copy.f(SupportCallText.ringingAttempt, {'attempt': current.ringAttempt!, 'max': current.ringMaxAttempts!})}',
                      ),
                  ],
                ),
              ),
            ),
          ),
        if (c.sharing) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            color: t.successSoft,
            child: Row(
              children: [
                _Dot(t.success),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    copy.t(SupportCallText.sharingTitle),
                    style: t.small.copyWith(color: t.fg),
                  ),
                ),
                const SizedBox(width: 8),
                SupportCallBoardButton(
                  kind: SupportCallButtonKind.secondary,
                  label: copy.t(SupportCallText.stopSharing),
                  height: 32,
                  fontSize: 13,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  onPressed: () => unawaited(c.toggleShare()),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.line)),
            ),
            child: Text(copy.t(SupportCallText.sharingBody), style: t.cap),
          ),
        ] else
          _stage(),
        Expanded(
          child: c.captions ? _captions() : const SizedBox.shrink(),
        ),
        _controls(),
      ],
    );
  }

  Widget _reconnecting() {
    final current = call!;
    final attempt = current.reconnectAttempt;
    final max = current.reconnectMaxAttempts;
    final detail = c.reconnectDetail;
    final deadline = detail?.deadlineAt ?? current.reconnectDeadlineAt;
    final reason =
        detail?.reason ??
        switch (current.reconnectReason) {
          'network_changed' => SupportReconnectReason.networkChanged,
          'lost' => SupportReconnectReason.lost,
          _ => null,
        };
    final title = switch (reason) {
      SupportReconnectReason.networkChanged
          when detail?.network == SupportNetworkKind.cellular =>
        copy.t(SupportCallText.reconnectMobileData),
      SupportReconnectReason.networkChanged => copy.t(
        SupportCallText.reconnectNetworkChanged,
      ),
      SupportReconnectReason.lost => copy.t(SupportCallText.reconnectLost),
      null => copy.t(SupportCallText.reconnectingTitle),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.warningSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: SupportIcon(SupportIconGlyph.wifi, size: 20, color: t.warning),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: t.body.copyWith(
                          color: t.fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        deadline == null && attempt != null && max != null
                            ? '${copy.f(SupportCallText.reconnectAttempt, {'attempt': attempt, 'max': max})}. ${copy.t(SupportCallText.reconnectNote)}'
                            : copy.t(SupportCallText.reconnectNote),
                        style: t.body,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _stage(avatar: 72, opacity: 0.6, speaking: false),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: t.line)),
            ),
            child: _captions(paused: true),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: t.line)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (deadline != null) ...[
                _Ticker(
                  builder: (context) => Text(
                    copy.f(SupportCallText.reconnectTrying, {
                      'seconds': deadline
                          .difference(DateTime.now())
                          .inSeconds
                          .clamp(0, 1 << 30),
                    }),
                    textAlign: TextAlign.center,
                    style: t.cap,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SupportCallBoardButton(
                kind: SupportCallButtonKind.primary,
                icon: SupportIconGlyph.messages,
                label: copy.t(SupportCallText.continueInChat),
                height: 48,
                onPressed: () => unawaited(c.end('switched_to_chat')),
              ),
              const SizedBox(height: 10),
              SupportCallBoardButton(
                kind: SupportCallButtonKind.secondary,
                label: copy.t(SupportCallText.endCall),
                height: 48,
                onPressed: () => unawaited(c.end()),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({required String title, bool link = false}) {
    final pending = c.summaryState == 'pending' && c.summary.isEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: t.body.copyWith(color: t.fg, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (pending)
            Text(copy.t(SupportCallText.summaryPending), style: t.body)
          else
            for (var i = 0; i < c.summary.length; i++)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 18, child: Text('•', style: t.body)),
                    Expanded(child: Text(c.summary[i], style: t.body)),
                  ],
                ),
              ),
          if (link && (call?.transcriptAvailable ?? false)) ...[
            const SizedBox(height: 8),
            _TranscriptToggle(controller: c, copy: copy, screen: this),
          ],
        ],
      ),
    );
  }

  Widget _ended() {
    final current = call!;
    final names = [
      if (current.participants.any((item) => item.kind == 'ai'))
        copy.f(SupportCallText.aiAssistantOf, {'brand': brand}),
      for (final item in current.staff) item.displayName,
    ];
    final joiner = supportPick(copy.language, ' and ', ' et ', ' and ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    copy.t(SupportCallText.callEnded),
                    style: t.disp(18, 26),
                  ),
                ),
                if (names.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    copy.f(SupportCallText.endedWith, {
                      'duration': supportCallDuration(current.durationSeconds),
                      'names': names.join(joiner),
                    }),
                    style: t.small.copyWith(color: t.muted),
                  ),
                ],
                if (c.summary.isNotEmpty || c.summaryState == 'pending') ...[
                  const SizedBox(height: 16),
                  _summaryCard(
                    title: copy.t(SupportCallText.summary),
                    link: true,
                  ),
                ] else if (current.transcriptAvailable) ...[
                  const SizedBox(height: 16),
                  _TranscriptToggle(controller: c, copy: copy, screen: this),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    SupportIcon(SupportIconGlyph.record, size: 14, color: t.muted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        current.recordingActive
                            ? copy.f(SupportCallText.recordedNote, {
                                'days': current.retentionDays,
                              })
                            : copy.t(SupportCallText.notRecordedNote),
                        style: t.cap,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  copy.t(SupportCallText.didItHelp),
                  style: t.body.copyWith(
                    color: t.fg,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                if (c.rated != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(copy.t(SupportCallText.thanks), style: t.body),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: SupportCallBoardButton(
                          kind: SupportCallButtonKind.secondary,
                          label: copy.t(SupportCallText.yes),
                          onPressed: () => unawaited(c.rate(true)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SupportCallBoardButton(
                          kind: SupportCallButtonKind.secondary,
                          label: copy.t(SupportCallText.no),
                          onPressed: () => unawaited(c.rate(false)),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        _bottom([
          SupportCallBoardButton(
            kind: SupportCallButtonKind.primary,
            label: copy.t(SupportCallText.backToChat),
            onPressed: c.dismiss,
          ),
        ]),
      ],
    );
  }

  Widget _dropped() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.warningSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SupportIcon(SupportIconGlyph.offline, size: 18, color: t.warning),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          copy.t(SupportCallText.droppedBody),
                          style: t.small.copyWith(color: t.fg),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (c.summary.isNotEmpty) ...[
                const SizedBox(height: 10),
                _summaryCard(title: copy.t(SupportCallText.soFar)),
              ],
            ],
          ),
        ),
      ),
      _bottom(row: true, [
        SupportCallBoardButton(
          kind: SupportCallButtonKind.secondary,
          label: copy.t(SupportCallText.callAgain),
          onPressed: () {
            c.dismiss();
            c.openStart();
          },
        ),
        SupportCallBoardButton(
          kind: SupportCallButtonKind.primary,
          label: copy.t(SupportCallText.reply),
          onPressed: c.dismiss,
        ),
      ]),
    ],
  );
}

class _TranscriptToggle extends StatefulWidget {
  const _TranscriptToggle({
    required this.controller,
    required this.copy,
    required this.screen,
  });
  final SupportCallController controller;
  final SupportCallCopy copy;
  final _CallScreen screen;
  @override
  State<_TranscriptToggle> createState() => _TranscriptToggleState();
}

class _TranscriptToggleState extends State<_TranscriptToggle> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final t = SupportCallTokens.of(context);
    final segments = widget.controller.segments
        .where((item) => item.activity == null)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          child: GestureDetector(
            onTap: () {
              setState(() => _open = !_open);
              if (_open) unawaited(widget.controller.showTranscript());
            },
            child: Text(
              widget.copy.t(
                _open
                    ? SupportCallText.hideTranscript
                    : SupportCallText.readTranscript,
              ),
              style: TextStyle(
                fontSize: 13,
                height: 20 / 13,
                fontWeight: FontWeight.w500,
                color: t.primaryText,
              ),
            ),
          ),
        ),
        if (_open)
          for (final item in segments)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 72,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(widget.screen._speaker(item), style: t.cap),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item.text, style: t.body)),
                ],
              ),
            ),
      ],
    );
  }
}

class _CallbackView extends StatefulWidget {
  const _CallbackView(this.controller, this.copy);
  final SupportCallController controller;
  final SupportCallCopy copy;
  @override
  State<_CallbackView> createState() => _CallbackViewState();
}

class _CallbackViewState extends State<_CallbackView> {
  bool? _asap;
  SupportCallbackSlot? _slot;

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    if (c.slots == null && c.phase == SupportCallPhase.callbackOffer) {
      unawaited(c.loadSlots());
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = SupportCallTokens.of(context);
    final c = widget.controller;
    final copy = widget.copy;
    final a = c.availability;
    final booked = c.phase == SupportCallPhase.callbackBooked
        ? c.callback
        : null;
    final asapAllowed = a?.callbackAsap ?? true;
    final slotsAllowed = a?.callbackSlots ?? true;
    final asap = _asap ?? (asapAllowed && !slotsAllowed);
    Widget option({
      required bool selected,
      required String title,
      required VoidCallback onTap,
      List<Widget> children = const [],
    }) => Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? t.raised : null,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? t.fg : t.line),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3, right: 2),
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? t.primaryText : t.control,
                      width: selected ? 5 : 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: t.body.copyWith(
                        color: t.fg,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    ...children,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final slots = c.slots;
    final position = slots?.queuePosition;
    final when = booked?.scheduledFor;
    String? bookedLabel;
    if (booked != null && when != null) {
      for (final item in slots?.slots ?? const <SupportCallbackSlot>[]) {
        if (item.startsAt.isAtSameMomentAs(when)) bookedLabel = item.label;
      }
      bookedLabel ??= MaterialLocalizations.of(
        context,
      ).formatTimeOfDay(TimeOfDay.fromDateTime(when.toLocal()));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (booked == null) ...[
                  Text(
                    c.call?.callbackOffered == true
                        ? copy.f(SupportCallText.nobodyFreeBody, {
                            'seconds': a?.ringSeconds ?? 45,
                          })
                        : copy.t(SupportCallText.bookCallBody),
                    style: t.body,
                  ),
                  const SizedBox(height: 14),
                  if (asapAllowed)
                    option(
                      selected: asap,
                      title: copy.t(SupportCallText.ringWhenFree),
                      onTap: () => setState(() => _asap = true),
                      children: [
                        if (position != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            copy.f(SupportCallText.queuePosition, {
                              'position': position,
                            }),
                            style: t.cap,
                          ),
                        ],
                      ],
                    ),
                  if (asapAllowed && slotsAllowed) const SizedBox(height: 8),
                  if (slotsAllowed)
                    option(
                      selected: !asap,
                      title: copy.t(SupportCallText.pickTime),
                      onTap: () => setState(() => _asap = false),
                      children: [
                        const SizedBox(height: 2),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: slots == null
                              ? const SizedBox.shrink()
                              : slots.slots.isEmpty
                              ? Text(
                                  copy.t(SupportCallText.noSlots),
                                  style: t.cap,
                                )
                              : Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final item in slots.slots)
                                      SupportCallBoardButton(
                                        kind: _slot == item && !asap
                                            ? SupportCallButtonKind.primary
                                            : SupportCallButtonKind.secondary,
                                        label: item.label,
                                        height: 32,
                                        fontSize: 13,
                                        selected: _slot == item && !asap,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        onPressed: () => setState(() {
                                          _asap = false;
                                          _slot = item;
                                        }),
                                      ),
                                  ],
                                ),
                        ),
                        if (slots?.timezone != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              copy.f(SupportCallText.slotsNote, {
                                'timezone': slots!.timezone!,
                              }),
                              style: t.cap,
                            ),
                          ),
                      ],
                    ),
                ] else
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: t.successSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SupportIcon(SupportIconGlyph.check, size: 16, color: t.success),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  bookedLabel == null
                                      ? copy.t(
                                          SupportCallText.callbackBookedAsap,
                                        )
                                      : copy.f(
                                          SupportCallText.callbackBookedAt,
                                          {'time': bookedLabel},
                                        ),
                                  style: t.body.copyWith(
                                    color: t.fg,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            booked.reminderEmail
                                ? '${copy.t(SupportCallText.callbackReminder)} ${copy.t(SupportCallText.callbackBookedBody)}'
                                : copy.t(SupportCallText.callbackBookedBody),
                            style: t.small,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: t.line)),
          ),
          child: booked != null
              ? SupportCallBoardButton(
                  kind: SupportCallButtonKind.secondary,
                  label: copy.t(SupportCallText.cancelCallback),
                  onPressed: c.busy
                      ? null
                      : () => unawaited(c.cancelCallback()),
                )
              : SupportCallBoardButton(
                  kind: SupportCallButtonKind.primary,
                  label: copy.t(SupportCallText.bookCallback),
                  onPressed: c.busy || (!asap && _slot == null)
                      ? null
                      : () => unawaited(
                          c.bookCallback(at: asap ? null : _slot!.startsAt),
                        ),
                ),
        ),
      ],
    );
  }
}

(Color, Color) _tint(SupportCallParticipant person) =>
    supportAvatarTints[supportTintIndex(person.displayName)];
