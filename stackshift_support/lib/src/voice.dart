import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:audio_waveforms/audio_waveforms.dart';
import 'package:flutter/material.dart';
import 'client.dart';
import 'copy.dart';
import 'models.dart';
import 'support_icon.dart';
import 'theme.dart';
import 'upload.dart';

abstract class SupportVoiceCapture {
  Future<bool> start(String path);
  Future<String?> stop();
  Future<void> dispose();
}

class SupportPlatformVoiceCapture implements SupportVoiceCapture {
  final _recorder = RecorderController();
  Future<bool>? _starting;
  Future<void>? _released;

  @override
  Future<bool> start(String path) =>
      _released != null ? Future.value(false) : _starting ??= _record(path);

  Future<bool> _record(String path) async {
    if (!await _recorder.checkPermission() || _released != null) return false;
    await _recorder.record(
      path: path,
      recorderSettings: const RecorderSettings(
        androidEncoderSettings: AndroidEncoderSettings(
          androidEncoder: AndroidEncoder.aacLc,
        ),
        iosEncoderSettings: IosEncoderSetting(
          iosEncoder: IosEncoder.kAudioFormatMPEG4AAC,
        ),
        sampleRate: 44100,
        bitRate: 64000,
      ),
    );
    return _recorder.isRecording;
  }

  @override
  Future<String?> stop() async {
    await _settled();
    return _released != null ? null : _recorder.stop();
  }

  Future<void> _settled() async {
    try {
      await _starting;
    } catch (_) {}
  }

  @override
  Future<void> dispose() => _released ??= _release();

  Future<void> _release() async {
    await _settled();
    try {
      if (_recorder.isRecording) await _recorder.stop();
    } finally {
      _recorder.dispose();
    }
  }
}

@visibleForTesting
SupportVoiceCapture Function() supportVoiceCapture =
    SupportPlatformVoiceCapture.new;

enum SupportVoiceState { idle, requesting, recording, uploading }

class SupportVoiceController extends ChangeNotifier {
  SupportVoiceController(this.client, this.onReady);
  final StackshiftSupportClient client;
  final Future<void> Function(SupportAttachment file) onReady;
  SupportVoiceState state = SupportVoiceState.idle;
  int seconds = 0;
  bool failed = false;
  String? _file;
  SupportVoiceCapture? _capture;
  Timer? _timer;
  final _clock = Stopwatch();
  Completer<void>? _cancellation;
  bool _disposed = false;

  bool get busy => state != SupportVoiceState.idle;
  bool get canRetry => failed && _file != null && File(_file!).existsSync();

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  Future<void> start() async {
    if (busy) return;
    failed = false;
    _discardFile();
    state = SupportVoiceState.requesting;
    _emit();
    final capture = _capture = supportVoiceCapture();
    final path =
        '${Directory.systemTemp.path}/stackshift-voice-${DateTime.now().microsecondsSinceEpoch}.m4a';
    bool started;
    try {
      started = await capture.start(path);
    } catch (_) {
      started = false;
    }
    if (_disposed || _capture != capture) {
      await capture.dispose();
      return;
    }
    if (!started) {
      _capture = null;
      await capture.dispose();
      state = SupportVoiceState.idle;
      failed = true;
      _emit();
      return;
    }
    seconds = 0;
    _clock
      ..reset()
      ..start();
    state = SupportVoiceState.recording;
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final elapsed = math.min(
        supportVoiceNoteLimit.inSeconds,
        _clock.elapsed.inSeconds,
      );
      if (elapsed != seconds) {
        seconds = elapsed;
        _emit();
      }
      if (_clock.elapsed >= supportVoiceNoteLimit) unawaited(send());
    });
    _emit();
  }

  Future<String?> _stopCapture() async {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
    final capture = _capture;
    _capture = null;
    if (capture == null) return null;
    try {
      return await capture.stop();
    } catch (_) {
      return null;
    } finally {
      await capture.dispose();
    }
  }

  Future<void> send() async {
    if (state != SupportVoiceState.recording) return;
    state = SupportVoiceState.uploading;
    _emit();
    final path = await _stopCapture();
    if (_disposed) return;
    if (path == null) {
      state = SupportVoiceState.idle;
      failed = true;
      _emit();
      return;
    }
    _file = path;
    await _upload();
  }

  Future<void> retry() async {
    if (!canRetry || busy) return;
    state = SupportVoiceState.uploading;
    failed = false;
    _emit();
    await _upload();
  }

  Future<void> _upload() async {
    final path = _file!;
    final cancellation = _cancellation = Completer<void>();
    final epoch = client.generation;
    try {
      final bytes = await File(path).readAsBytes();
      final reserved = await client.uploadBytes(
        'voice-note.m4a',
        supportVoiceNoteType,
        bytes,
        audio: true,
        cancellation: cancellation.future,
      );
      final ready = reserved.ready
          ? reserved
          : await client.readyAttachment(
              reserved.id,
              cancellation: cancellation.future,
            );
      if (_disposed || cancellation.isCompleted) return;
      client.assertGeneration(epoch);
      await onReady(ready);
      _discardFile();
      state = SupportVoiceState.idle;
    } catch (_) {
      if (_disposed || cancellation.isCompleted) return;
      state = SupportVoiceState.idle;
      failed = true;
    }
    _emit();
  }

  Future<void> cancel() async {
    if (_cancellation?.isCompleted == false) _cancellation!.complete();
    await _stopCapture();
    _discardFile();
    seconds = 0;
    failed = false;
    state = SupportVoiceState.idle;
    _emit();
  }

  void _discardFile() {
    final path = _file;
    _file = null;
    if (path != null) {
      try {
        File(path).deleteSync();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_cancellation?.isCompleted == false) _cancellation!.complete();
    _timer?.cancel();
    final capture = _capture;
    _capture = null;
    if (capture != null) unawaited(capture.dispose());
    _discardFile();
    super.dispose();
  }
}

String supportVoiceClock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

class SupportVoicePanel extends StatelessWidget {
  const SupportVoicePanel({super.key, required this.voice, required this.copy});
  final SupportVoiceController voice;
  final SupportCopy copy;

  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (voice.state == SupportVoiceState.recording)
          Semantics(
            liveRegion: true,
            container: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 0, 8),
              child: Row(
                children: [
                  _Pulse(color: p.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${supportVoiceClock(voice.seconds)} / ${supportVoiceClock(supportVoiceNoteLimit.inSeconds)}',
                      style: SupportType.meta.copyWith(
                        color: p.fg2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: copy.t(SupportText.cancelRecording),
                    excludeSemantics: true,
                    child: TextButton(
                      style: _recordingAction(p.fg2, Colors.transparent),
                      onPressed: () => unawaited(voice.cancel()),
                      child: Text(copy.t(SupportText.cancel)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: copy.t(SupportText.sendVoiceNote),
                    excludeSemantics: true,
                    child: FilledButton(
                      style: _recordingAction(p.onAccent, p.accent),
                      onPressed: () => unawaited(voice.send()),
                      child: Text(copy.t(SupportText.send)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (voice.state == SupportVoiceState.uploading)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
              child: Text(
                copy.t(SupportText.sendingVoiceNote),
                style: SupportType.meta.copyWith(color: p.muted),
              ),
            ),
          ),
        if (voice.failed)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
            decoration: BoxDecoration(
              color: p.danger.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SupportIcon(
                        SupportIconGlyph.alert,
                        size: 16,
                        color: p.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          copy.t(SupportText.voiceNoteFailed),
                          style: SupportType.label.copyWith(color: p.fg),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (voice.canRetry)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.fg,
                          side: BorderSide(color: p.strong),
                        ),
                        onPressed: voice.busy
                            ? null
                            : () => unawaited(voice.retry()),
                        child: Text(copy.t(SupportText.retry)),
                      ),
                    const SizedBox(width: 4),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: p.fg2),
                      onPressed: () => unawaited(voice.cancel()),
                      child: Text(copy.t(SupportText.cancel)),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.color});
  final Color color;
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 1.0, end: 0.35).animate(_animation),
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    ),
  );
}

bool supportIsVoiceNote(SupportAttachment file) =>
    file.contentType.toLowerCase().startsWith('audio/');

const _bars = 22;

List<double> supportWaveformBars(List<double> samples) {
  if (samples.isEmpty) return List.filled(_bars, 4);
  final rms = List<double>.generate(_bars, (index) {
    final start = index * samples.length ~/ _bars;
    final end = math.max(start + 1, (index + 1) * samples.length ~/ _bars);
    var sum = 0.0;
    for (var i = start; i < end && i < samples.length; i++) {
      sum += samples[i] * samples[i];
    }
    return math.sqrt(sum / (end - start));
  });
  final peak = rms.reduce(math.max);
  if (peak <= 0) return List.filled(_bars, 4);
  return [for (final value in rms) 4 + 18 * (value / peak)];
}

class SupportVoiceNote extends StatefulWidget {
  const SupportVoiceNote({
    super.key,
    required this.client,
    required this.file,
    required this.copy,
  });
  final StackshiftSupportClient client;
  final SupportAttachment file;
  final SupportCopy copy;
  @override
  State<SupportVoiceNote> createState() => _SupportVoiceNoteState();
}

class _SupportVoiceNoteState extends State<SupportVoiceNote> {
  PlayerController? _player;
  StreamSubscription<int>? _position;
  StreamSubscription<void>? _completion;
  List<double> _heights = List.filled(_bars, 4);
  int _duration = 0, _elapsed = 0;
  bool _playing = false, _started = false, _ready = false;

  @override
  void initState() {
    super.initState();
    if (widget.file.ready) unawaited(_load());
  }

  Future<void> _load() async {
    final player = PlayerController();
    try {
      final path =
          '${Directory.systemTemp.path}/stackshift-voice-${widget.file.id}.m4a';
      final target = File(path);
      if (!await target.exists()) {
        final bytes = await widget.client.downloadAttachment(widget.file.id);
        await target.writeAsBytes(bytes, flush: true);
      }
      if (!mounted) {
        player.dispose();
        return;
      }
      await player.preparePlayer(path: path, shouldExtractWaveform: false);
      await player.setFinishMode(finishMode: FinishMode.pause);
      if (!mounted) {
        player.dispose();
        return;
      }
      _player = player;
      _position = player.onCurrentDurationChanged.listen((value) {
        if (mounted) setState(() => _elapsed = value);
      });
      _completion = player.onCompletion.listen((_) {
        if (!mounted) return;
        setState(() {
          _playing = false;
          _started = false;
          _elapsed = 0;
        });
        unawaited(player.seekTo(0));
      });
      setState(() {
        _duration = player.maxDuration;
        _ready = true;
      });
      final samples = await player.waveformExtraction.extractWaveformData(
        path: path,
        noOfSamples: _bars * 10,
      );
      if (mounted) setState(() => _heights = supportWaveformBars(samples));
    } catch (_) {
      if (_player == null) player.dispose();
    }
  }

  Future<void> _toggle() async {
    final player = _player;
    if (player == null) return;
    try {
      if (_playing) {
        await player.pausePlayer();
        if (mounted) setState(() => _playing = false);
      } else {
        await player.startPlayer();
        if (mounted) {
          setState(() {
            _playing = true;
            _started = true;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _playing = false);
    }
  }

  void _seek(double fraction) {
    final player = _player;
    if (player == null || _duration <= 0) return;
    final target = (fraction.clamp(0.0, 1.0) * _duration).round();
    setState(() {
      _elapsed = target;
      _started = true;
    });
    unawaited(player.seekTo(target));
  }

  @override
  void dispose() {
    _position?.cancel();
    _completion?.cancel();
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = SupportPalette.of(context), copy = widget.copy;
    final progress = _duration <= 0 || !_started
        ? 0.0
        : (_elapsed / _duration).clamp(0.0, 1.0);
    final elapsed = supportVoiceClock(_elapsed ~/ 1000);
    final total = supportVoiceClock(_duration ~/ 1000);
    const step = 5000;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          enabled: _ready,
          label: copy.t(
            _playing ? SupportText.pauseVoiceNote : SupportText.playVoiceNote,
          ),
          excludeSemantics: true,
          child: GestureDetector(
            onTap: _ready ? () => unawaited(_toggle()) : null,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: p.fg, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: SupportIcon(
                _playing ? SupportIconGlyph.pause : SupportIconGlyph.play,
                size: 14,
                stroke: 1,
                color: p.bg,
                filled: true,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          slider: true,
          label: copy.t(SupportText.voiceNotePosition),
          value: copy
              .t(SupportText.voiceNoteValue)
              .replaceAll('{elapsed}', elapsed)
              .replaceAll('{total}', total),
          onIncrease: _ready
              ? () => _seek((_elapsed + step) / math.max(1, _duration))
              : null,
          onDecrease: _ready
              ? () => _seek((_elapsed - step) / math.max(1, _duration))
              : null,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _seek(details.localPosition.dx / 108),
            onHorizontalDragUpdate: (details) =>
                _seek(details.localPosition.dx / 108),
            child: SizedBox(
              width: 108,
              height: 24,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  for (var i = 0; i < _bars; i++) ...[
                    if (i > 0) const SizedBox(width: 2),
                    Container(
                      width: 3,
                      height: _heights[i],
                      decoration: BoxDecoration(
                        color: p.fg.withValues(
                          alpha: _started && (i + 0.5) / _bars <= progress
                              ? 0.9
                              : 0.4,
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          _started ? elapsed : total,
          style: SupportType.meta.copyWith(
            color: p.fg2,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

ButtonStyle _recordingAction(Color foreground, Color background) =>
    TextButton.styleFrom(
      foregroundColor: foreground,
      backgroundColor: background,
      minimumSize: const Size(0, 32),
      fixedSize: const Size.fromHeight(32),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
    );
