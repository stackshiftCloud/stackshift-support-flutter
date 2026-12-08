import 'dart:async';
import 'package:flutter/material.dart';
import 'client.dart';
import 'copy.dart';
import 'models.dart';
import 'support_icon.dart';
import 'theme.dart';
import 'widgets.dart';

class SupportOfflineBanner extends StatelessWidget {
  const SupportOfflineBanner({super.key, required this.copy});
  final SupportCopy copy;
  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: p.warningSoft,
          border: Border(bottom: BorderSide(color: p.line)),
        ),
        child: Row(
          children: [
            SupportIcon(SupportIconGlyph.offline, size: 16, color: p.warning),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                copy.t(SupportText.offline),
                style: SupportType.meta.copyWith(color: p.fg2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SupportWaitingStrip extends StatelessWidget {
  const SupportWaitingStrip({
    super.key,
    required this.conversation,
    required this.copy,
    this.availability,
  });
  final SupportConversation conversation;
  final SupportAvailability? availability;
  final SupportCopy copy;
  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    final members = availability?.members ?? const [];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: Row(
        children: [
          if (members.isNotEmpty) ...[
            SupportTeamStack(members: members, size: 24, overlap: 4),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  conversation.handover?.expectedWaitLabel ??
                      copy.t(SupportText.waitingFallback),
                  style: SupportType.meta.copyWith(
                    fontSize: 13,
                    height: 18 / 13,
                    color: p.fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  copy.t(SupportText.waitingDetail),
                  style: SupportType.meta.copyWith(color: p.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: p.warning,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: p.warningSoft, spreadRadius: 4)],
            ),
          ),
        ],
      ),
    );
  }
}

final _identitySkipped = Expando<int>();

class SupportIdentityCard extends StatefulWidget {
  const SupportIdentityCard({
    super.key,
    required this.client,
    required this.copy,
  });
  final StackshiftSupportClient client;
  final SupportCopy copy;
  @override
  State<SupportIdentityCard> createState() => _SupportIdentityCardState();
}

class _SupportIdentityCardState extends State<SupportIdentityCard> {
  final _email = TextEditingController();
  SupportVisitorProfile? _profile;
  bool _saving = false, _saved = false;
  SupportText? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final epoch = widget.client.generation;
    try {
      final profile = await widget.client.profile();
      if (mounted && epoch == widget.client.generation) {
        setState(() => _profile = profile);
      }
    } catch (_) {}
  }

  bool get _skipped =>
      _identitySkipped[widget.client] == widget.client.generation;

  Future<void> _save() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = SupportText.profileInvalid);
      return;
    }
    final epoch = widget.client.generation;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final profile = await widget.client.setProfile(email: email);
      if (!mounted || epoch != widget.client.generation) return;
      setState(() {
        _profile = profile;
        _saved = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error =
            error is SupportRequestException &&
                [400, 422].contains(error.statusCode)
            ? SupportText.profileInvalid
            : SupportText.profileFailed,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context), copy = widget.copy;
    final profile = _profile;
    if (_saved) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          copy.t(SupportText.profileSaved),
          style: SupportType.meta.copyWith(color: p.muted),
        ),
      );
    }
    if (profile == null ||
        profile.identified ||
        (profile.email?.isNotEmpty ?? false) ||
        _skipped) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SupportCard(
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                copy.t(SupportText.profileTitle),
                style: SupportType.label.copyWith(
                  color: p.fg,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                copy.t(SupportText.profileBody),
                style: SupportType.meta.copyWith(color: p.muted),
              ),
              const SizedBox(height: 12),
              Text(
                copy.t(SupportText.email),
                style: SupportType.meta.copyWith(color: p.fg2),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _email,
                enabled: !_saving,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                style: SupportType.body.copyWith(color: p.fg),
                decoration: InputDecoration(
                  hintText: 'you@company.com',
                  errorText: _error == null ? null : copy.t(_error!),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(copy.t(SupportText.save)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => setState(
                              () => _identitySkipped[widget.client] =
                                  widget.client.generation,
                            ),
                      child: Text(copy.t(SupportText.notNow)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }
}
