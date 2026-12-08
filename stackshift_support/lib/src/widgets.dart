import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'client.dart';
import 'copy.dart';
import 'models.dart';
import 'support_icon.dart';
import 'theme.dart';

const supportLogoTile = Color(0xFF18141F);

class SupportBrandMark extends StatelessWidget {
  const SupportBrandMark({
    super.key,
    required this.client,
    this.size = 36,
    this.ai = false,
    this.radius,
  });
  final StackshiftSupportClient client;
  final double size;
  final bool ai;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    final corner = radius ?? (size * 0.3).roundToDouble();
    final (badge, glyph) = size <= 28
        ? (12.0, 7.0)
        : size <= 32
        ? (13.0, 8.0)
        : size <= 36
        ? (15.0, 10.0)
        : (16.0, 11.0);
    return ValueListenableBuilder<SupportBranding?>(
      valueListenable: client.branding,
      builder: (context, branding, _) {
        final name = branding?.brandName?.trim() ?? '';
        final fallback = Center(
          child: Text(
            name.isEmpty ? '' : name.characters.first.toUpperCase(),
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: size * 0.45,
              height: 1,
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
            ),
          ),
        );
        Widget image = fallback;
        final asset = branding?.logoAssetPath;
        final url = branding?.logoUrl;
        if (asset != null) {
          image = FutureBuilder<Uint8List?>(
            future: client.brandLogo(asset),
            builder: (context, snapshot) => snapshot.data == null
                ? fallback
                : Image.memory(
                    snapshot.data!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback,
                  ),
          );
        } else if (url != null && Uri.tryParse(url)?.scheme == 'https') {
          image = Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          );
        }
        return SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: size,
                height: size,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: supportLogoTile,
                  borderRadius: BorderRadius.circular(corner),
                  border: Border.all(color: const Color(0x14FFFFFF)),
                ),
                child: image,
              ),
              if (ai)
                Positioned(
                  right: -3,
                  bottom: -3,
                  child: Container(
                    width: badge + 4,
                    height: badge + 4,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.bg, width: 2),
                    ),
                    child: SupportIcon(
                      SupportIconGlyph.aiStar,
                      size: glyph,
                      stroke: 1.6,
                      filled: true,
                      color: p.onAccent,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

const supportAvatarTints = [
  (Color(0xFFF4DCAE), Color(0xFF8A5A0D)),
  (Color(0xFFF4D3C4), Color(0xFF8A3D1C)),
  (Color(0xFFC9E4E2), Color(0xFF1D5B55)),
];

String supportInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part.characters.first.toUpperCase())
      .join();
  return parts.isEmpty ? '?' : parts;
}

int supportTintIndex(String name) =>
    name.trim().codeUnits.fold<int>(0, (sum, unit) => sum + unit) %
    supportAvatarTints.length;

class SupportTintedAvatar extends StatelessWidget {
  const SupportTintedAvatar(
    this.name, {
    super.key,
    this.size = 26,
    this.fontSize = 9,
    this.ring,
  });
  final String name;
  final double size, fontSize;
  final Color? ring;
  @override
  Widget build(BuildContext context) {
    final (background, foreground) = supportAvatarTints[supportTintIndex(name)];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        boxShadow: ring == null
            ? null
            : [BoxShadow(color: ring!, spreadRadius: 2)],
      ),
      child: Text(
        supportInitials(name),
        style: TextStyle(
          color: foreground,
          fontSize: fontSize,
          height: 1,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class SupportInitialsAvatar extends StatelessWidget {
  const SupportInitialsAvatar(this.text, {super.key, this.size = 28});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.raised,
        shape: BoxShape.circle,
        border: Border.all(color: p.bg, width: 2),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: p.fg2,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class SupportTeamStack extends StatelessWidget {
  const SupportTeamStack({
    super.key,
    required this.members,
    this.size = 26,
    this.overlap = 5,
  });
  final List<SupportTeamMember> members;
  final double size, overlap;
  @override
  Widget build(BuildContext context) {
    final ring = SupportPalette.of(context).surface;
    final shown = members.take(3).toList();
    final step = size - overlap;
    return SizedBox(
      width: size + (shown.length - 1) * step,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * step,
              child: SupportTintedAvatar(
                shown[i].displayName,
                size: size,
                ring: ring,
              ),
            ),
        ],
      ),
    );
  }
}

class SupportChip extends StatelessWidget {
  const SupportChip({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
  });
  final String label;
  final Color background, foreground;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 12,
        height: 18 / 12,
        color: foreground,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}

class SupportStatusChip extends StatelessWidget {
  const SupportStatusChip({
    super.key,
    required this.conversation,
    required this.copy,
  });
  final SupportConversation conversation;
  final SupportCopy copy;
  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    return switch (supportConversationStatus(conversation)) {
      SupportText.stateResolved => SupportChip(
        label: copy.t(SupportText.stateResolved),
        background: p.raised,
        foreground: p.fg2,
      ),
      SupportText.waitingForTeam => SupportChip(
        label: copy.t(SupportText.waitingForTeam),
        background: p.warningSoft,
        foreground: p.warning,
      ),
      SupportText.answeredByAi => SupportChip(
        label: copy.t(SupportText.answeredByAi),
        background: p.accentSoft,
        foreground: p.fg,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

SupportText? supportConversationStatus(SupportConversation conversation) {
  if (conversation.state == 'resolved') return SupportText.stateResolved;
  if (conversation.aiState == 'waiting_for_person') {
    return SupportText.waitingForTeam;
  }
  if (conversation.aiState == 'answering') return SupportText.answeredByAi;
  return null;
}

class SupportPoweredBy extends StatelessWidget {
  const SupportPoweredBy({
    super.key,
    required this.client,
    required this.copy,
    this.background,
  });
  final StackshiftSupportClient client;
  final SupportCopy copy;
  final Color? background;
  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<SupportBranding?>(
        valueListenable: client.branding,
        builder: (context, branding, _) => branding?.showAttribution == true
            ? Container(
                height: 28,
                color: background,
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SupportStackShiftMark(size: 12),
                    const SizedBox(width: 6),
                    Text(
                      copy.t(SupportText.poweredBy),
                      style: SupportType.meta.copyWith(
                        color: SupportPalette.of(context).muted,
                      ),
                    ),
                  ],
                ),
              )
            : const SizedBox.shrink(),
      );
}

class SupportStackShiftMark extends StatelessWidget {
  const SupportStackShiftMark({super.key, this.size = 12});
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: const CustomPaint(painter: _StackShiftMarkPainter()),
    ),
  );
}

class _StackShiftMarkPainter extends CustomPainter {
  const _StackShiftMarkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 16, size.height / 16);
    for (final (y, color) in const [
      (1.5, Color(0xFF7F0DF2)),
      (6.3, Color(0xFFA18BC7)),
      (11.1, Color(0xFF6A5A8A)),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(1, y, 14, 3.4),
          const Radius.circular(1.7),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_StackShiftMarkPainter oldDelegate) => false;
}

class SupportStateMessage extends StatelessWidget {
  const SupportStateMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
    this.danger = false,
    this.primary = true,
  });
  final SupportIconGlyph icon;
  final String title, body, action;
  final VoidCallback? onAction;
  final bool danger, primary;
  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.line),
              ),
              child: Center(
                child: SupportIcon(
                  icon,
                  size: 22,
                  color: danger ? p.danger : p.muted,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: SupportType.title.copyWith(color: p.fg),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              body,
              textAlign: TextAlign.center,
              style: SupportType.label.copyWith(color: p.muted),
            ),
            const SizedBox(height: 16),
            primary
                ? FilledButton(onPressed: onAction, child: Text(action))
                : OutlinedButton(onPressed: onAction, child: Text(action)),
          ],
        ),
      ),
    );
  }
}

class SupportCard extends StatelessWidget {
  const SupportCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: child,
    );
  }
}

String supportDayLabel(BuildContext context, SupportCopy copy, DateTime value) {
  final local = value.toLocal();
  final now = DateTime.now();
  final day = DateTime(local.year, local.month, local.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return copy.t(SupportText.today);
  if (diff == 1) return copy.t(SupportText.yesterday);
  return MaterialLocalizations.of(context).formatMediumDate(local);
}

String supportTime(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(value.toLocal()));

String supportShortWhen(
  BuildContext context,
  SupportCopy copy,
  DateTime value,
) {
  final local = value.toLocal();
  final now = DateTime.now();
  final minutes = now.difference(local).inMinutes;
  if (minutes < 1) return copy.t(SupportText.justNow);
  if (minutes < 60) {
    return copy.format(SupportText.minutesShort, 'n', '$minutes');
  }
  if (DateUtils.isSameDay(local, now)) return supportTime(context, local);
  final day = DateTime(local.year, local.month, local.day);
  final days = DateTime(now.year, now.month, now.day).difference(day).inDays;
  if (days == 1) return copy.t(SupportText.yesterday);
  if (days < 7) return supportWeekdayShort(copy.language, local.weekday);
  return '${local.day} ${supportMonthShort(copy.language, local.month)}';
}

bool supportOffline(Object? error) =>
    error is http.ClientException || error is TimeoutException;
