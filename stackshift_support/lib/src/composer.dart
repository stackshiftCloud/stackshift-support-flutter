import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'conversation_controller.dart';
import 'copy.dart';
import 'models.dart';
import 'support_icon.dart';
import 'theme.dart';
import 'ui.dart';
import 'upload.dart';
import 'voice.dart';
import 'widgets.dart';

class SupportComposer extends StatefulWidget {
  const SupportComposer({
    super.key,
    required this.controller,
    required this.copy,
    this.onCreated,
  });
  final SupportConversationController controller;
  final SupportCopy copy;
  final ValueChanged<String>? onCreated;
  @override
  State<SupportComposer> createState() => _SupportComposerState();
}

class _SupportComposerState extends State<SupportComposer> {
  final _text = TextEditingController();
  SupportUpload? _upload;
  Completer<void>? _uploadCancellation;
  bool _fileError = false;
  late final _voice = SupportVoiceController(
    widget.controller.client,
    _voiceReady,
  );
  @override
  void initState() {
    super.initState();
    _text.text = widget.controller.draft.body;
    widget.controller.addListener(_changed);
    _voice.addListener(_changed);
  }

  Future<void> _voiceReady(SupportAttachment file) async {
    widget.controller.addAttachment(file);
    await _send();
  }

  void _changed() {
    if (!mounted) return;
    final body = widget.controller.draft.body;
    if (_text.text != body)
      _text.value = TextEditingValue(
        text: body,
        selection: TextSelection.collapsed(offset: body.length),
      );
    setState(() {});
  }

  Future<void> _pick() async {
    final controller = widget.controller;
    final epoch = controller.client.generation;
    final cancellation = _uploadCancellation = Completer<void>();
    setState(() {
      _fileError = false;
      _upload = SupportUpload('');
    });
    try {
      final file = await pickSupportFile();
      if (!mounted || epoch != controller.client.generation || file == null)
        return;
      final upload = SupportUpload(file.name);
      setState(() => _upload = upload);
      final bytes = await supportFileBytes(file);
      if (!mounted || cancellation.isCompleted) return;
      controller.client.assertGeneration(epoch);
      final attachment = await controller.client.uploadBytes(
        file.name,
        supportFileTypes[file.extension?.toLowerCase()] ??
            'application/octet-stream',
        bytes,
        cancellation: cancellation.future,
        onProgress: (value) {
          if (mounted &&
              !cancellation.isCompleted &&
              epoch == controller.client.generation)
            setState(() => upload.progress = value);
        },
      );
      if (mounted &&
          !cancellation.isCompleted &&
          epoch == controller.client.generation)
        controller.addAttachment(attachment);
    } catch (error) {
      if (mounted && epoch == controller.client.generation)
        setState(() => _fileError = true);
    } finally {
      if (mounted) setState(() => _upload = null);
    }
  }

  Future<void> _send() async {
    final id = await widget.controller.send();
    if (mounted && id != null) widget.onCreated?.call(id);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller,
        draft = controller.draft,
        copy = widget.copy;
    final tooLong = utf8.encode(draft.body).length > 16384;
    final valid =
        draft.intent != null ||
        (!tooLong &&
            (draft.body.trim().isNotEmpty || draft.attachments.isNotEmpty) &&
            draft.attachments.every((file) => file.ready));
    final p = SupportPalette.of(context);
    final canPick =
        controller.canSend &&
        _upload == null &&
        !_voice.busy &&
        draft.attachments.length < 5;
    final showSend =
        valid ||
        draft.sending ||
        draft.intent != null ||
        draft.body.isNotEmpty ||
        draft.attachments.isNotEmpty;
    final canSubmit =
        controller.canSend && !draft.sending && valid && _upload == null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (draft.sendError != null && !supportOffline(draft.sendError))
                SupportFeedback(
                  text: copy.t(
                    draft.intent == null
                        ? SupportText.invalid
                        : SupportText.failed,
                  ),
                ),
              if (draft.intent != null)
                ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 6),
                  dense: true,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  leading: SupportIcon(
                    SupportIconGlyph.clock,
                    size: 16,
                    color: p.muted,
                  ),
                  title: Text(
                    copy.t(
                      draft.sending
                          ? SupportText.sending
                          : supportOffline(draft.sendError)
                          ? SupportText.waitingToSend
                          : SupportText.pendingMessage,
                    ),
                    style: SupportType.meta.copyWith(color: p.muted),
                  ),
                  subtitle: Text(
                    draft.intent!.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: SupportType.label.copyWith(color: p.fg2),
                  ),
                  children: [SelectableText(draft.intent!.body)],
                ),
              for (final file in draft.attachments)
                Row(
                  children: [
                    SupportIcon(
                      SupportIconGlyph.file,
                      size: 16,
                      color: p.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${file.filename} · ${copy.t(switch (file.state) {
                          'ready' => SupportText.ready,
                          'rejected' || 'deleted' => SupportText.rejected,
                          _ => SupportText.scanning,
                        })}',
                        style: SupportType.label.copyWith(color: p.fg2),
                      ),
                    ),
                    IconButton(
                      tooltip: copy.t(SupportText.remove),
                      onPressed: () => controller.removeAttachment(file.id),
                      icon: SupportIcon(
                        SupportIconGlyph.close,
                        size: 18,
                        color: p.muted,
                      ),
                    ),
                  ],
                ),
              if (_upload != null) ...[
                Text(
                  '${copy.t(SupportText.uploading)} ${_upload!.filename}',
                  style: SupportType.meta.copyWith(color: p.muted),
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: _upload!.progress > 0 ? _upload!.progress : null,
                ),
              ],
              if (_fileError)
                Text(
                  copy.t(SupportText.fileError),
                  style: SupportType.meta.copyWith(color: p.danger),
                ),
              PopScope(
                canPop:
                    _voice.state != SupportVoiceState.requesting &&
                    _voice.state != SupportVoiceState.recording,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) unawaited(_voice.cancel());
                },
                child: SupportVoicePanel(voice: _voice, copy: copy),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _roundButton(
                    tooltip:
                        '${copy.t(SupportText.attach)}. ${copy.t(SupportText.fileLimit)}',
                    onTap: canPick ? _pick : null,
                    child: SupportIcon(
                      SupportIconGlyph.attach,
                      size: 21,
                      color: p.muted,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      onChanged: controller.setBody,
                      minLines: 1,
                      maxLines: 6,
                      enabled: controller.canSend,
                      textCapitalization: TextCapitalization.sentences,
                      style: SupportType.body.copyWith(
                        color: p.fg,
                        height: 20 / 15,
                      ),
                      decoration: InputDecoration(
                        hintText: copy.t(SupportText.message),
                        hintStyle: SupportType.body.copyWith(
                          color: p.muted,
                          height: 20 / 15,
                        ),
                        filled: true,
                        fillColor: p.raised,
                        isDense: true,
                        constraints: const BoxConstraints(minHeight: 40),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          gapPadding: 0,
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          gapPadding: 0,
                          borderSide: BorderSide.none,
                        ),
                        disabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          gapPadding: 0,
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          gapPadding: 0,
                          borderSide: BorderSide.none,
                        ),
                        errorText: tooLong ? copy.t(SupportText.tooLong) : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  if (!showSend)
                    _roundButton(
                      tooltip: copy.t(SupportText.recordVoiceNote),
                      onTap: canPick && !draft.sending
                          ? () => unawaited(_voice.start())
                          : null,
                      child: SupportIcon(
                        SupportIconGlyph.mic,
                        size: 21,
                        color: p.muted,
                      ),
                    )
                  else ...[
                    _roundButton(
                      tooltip: copy.t(
                        draft.sending
                            ? SupportText.sending
                            : draft.intent != null
                            ? SupportText.retryOriginal
                            : SupportText.send,
                      ),
                      background: p.accent,
                      onTap: canSubmit ? _send : null,
                      child: draft.sending
                          ? SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.onAccent,
                              ),
                            )
                          : SupportIcon(
                              draft.intent != null
                                  ? SupportIconGlyph.refresh
                                  : SupportIconGlyph.send,
                              size: 18,
                              stroke: 2.2,
                              color: p.onAccent,
                            ),
                    ),
                  ],
                ],
              ),
              SupportPoweredBy(client: controller.client, copy: copy),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundButton({
    required String tooltip,
    required VoidCallback? onTap,
    required Widget child,
    Color? background,
  }) => Semantics(
    button: true,
    label: tooltip,
    enabled: onTap != null,
    excludeSemantics: true,
    child: Tooltip(
      message: tooltip,
      child: Material(
        color: background ?? const Color(0x00000000),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(dimension: 40, child: Center(child: child)),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    if (_uploadCancellation?.isCompleted == false)
      _uploadCancellation!.complete();
    widget.controller.removeListener(_changed);
    _voice.dispose();
    _text.dispose();
    super.dispose();
  }
}
