import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/src/copy.dart';
import 'package:stackshift_support/src/voice.dart';
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';

class FakeCapture implements SupportVoiceCapture {
  FakeCapture({this.allowed = true});
  final bool allowed;
  String? path;
  bool disposed = false;
  @override
  Future<bool> start(String path) async {
    if (!allowed) return false;
    this.path = path;
    return true;
  }

  @override
  Future<String?> stop() async {
    await File(path!).writeAsBytes(utf8.encode('m4a-bytes'));
    return path;
  }

  @override
  Future<void> dispose() async => disposed = true;
}

class HeldCapture implements SupportVoiceCapture {
  bool stopped = false;
  bool disposed = false;
  @override
  Future<bool> start(String path) async => true;

  @override
  Future<String?> stop() async {
    stopped = true;
    return null;
  }

  @override
  Future<void> dispose() async => disposed = true;
}

Map<String, dynamic> audioStatus(String state) => {
  'id': 'voice',
  'filename': 'voice-note.m4a',
  'state': state,
  'byte_size': 9,
  'declared_content_type': 'audio/mp4',
};

void main() {
  test('waveform bars are 22 RMS buckets scaled to 4 to 22', () {
    final bars = supportWaveformBars([
      for (var i = 0; i < 220; i++) i < 110 ? 0.1 : 0.8,
    ]);
    expect(bars, hasLength(22));
    expect(bars.reduce((a, b) => a < b ? a : b), greaterThanOrEqualTo(4));
    expect(bars.last, closeTo(22, 0.001));
    expect(bars.first, lessThan(bars.last));
    expect(supportWaveformBars(const []), List.filled(22, 4.0));
  });

  test(
    'voice uploads reserve and complete on the audio routes and poll until ready',
    () async {
      final calls = <String>[];
      var polls = 0;
      final client = testClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (request.url.host == 'objects.example.test') return jsonResponse({});
        if (request.url.path.endsWith('/audio')) {
          final payload = jsonDecode(request.body);
          expect(payload['source_channel'], 'flutter');
          expect(payload['content_type'], 'audio/mp4');
          return jsonResponse({
            'id': 'voice',
            'upload': {
              'url': 'https://objects.example.test/voice',
              'method': 'PUT',
              'headers': {
                'Content-Type': ['audio/mp4'],
              },
            },
          });
        }
        if (request.url.path.endsWith('/complete')) return jsonResponse({});
        polls++;
        return jsonResponse(audioStatus(polls < 3 ? 'scanning' : 'ready'));
      });
      final reserved = await client.uploadBytes(
        'voice-note.m4a',
        'audio/mp4',
        Uint8List.fromList(utf8.encode('m4a-bytes')),
        audio: true,
      );
      expect(reserved.state, 'scanning');
      final ready = await client.readyAttachment(
        reserved.id,
        interval: Duration.zero,
      );
      expect(ready.ready, isTrue);
      expect(calls.take(3), [
        'POST /support/native/v1/audio',
        'PUT /voice',
        'POST /support/native/v1/audio/voice/complete',
      ]);
      expect(
        calls.where((call) => call.endsWith('/attachments/voice/status')),
        hasLength(3),
      );
      await expectLater(
        client.uploadBytes('note.m4a', 'audio/mp4', Uint8List(4)),
        throwsA(isA<SupportRequestException>()),
      );
      client.dispose();
    },
  );

  test('recording sends a ready voice note and cleans up the file', () async {
    final capture = FakeCapture();
    supportVoiceCapture = () => capture;
    final client = testClient((request) async {
      if (request.url.host == 'objects.example.test') return jsonResponse({});
      if (request.url.path.endsWith('/audio')) {
        return jsonResponse({
          'id': 'voice',
          'upload': {
            'url': 'https://objects.example.test/voice',
            'method': 'PUT',
            'headers': <String, dynamic>{},
          },
        });
      }
      if (request.url.path.endsWith('/complete')) return jsonResponse({});
      return jsonResponse(audioStatus('ready'));
    });
    final sent = <SupportAttachment>[];
    final voice = SupportVoiceController(
      client,
      (file) async => sent.add(file),
    );
    await voice.start();
    expect(voice.state, SupportVoiceState.recording);
    await voice.send();
    expect(sent.single.id, 'voice');
    expect(voice.state, SupportVoiceState.idle);
    expect(voice.failed, isFalse);
    expect(File(capture.path!).existsSync(), isFalse);
    expect(capture.disposed, isTrue);
    voice.dispose();
    client.dispose();
  });

  test('a refused microphone fails without retry', () async {
    supportVoiceCapture = () => FakeCapture(allowed: false);
    final client = testClient((_) async => throw StateError('no request'));
    final voice = SupportVoiceController(client, (_) async {});
    await voice.start();
    expect(voice.failed, isTrue);
    expect(voice.canRetry, isFalse);
    expect(voice.state, SupportVoiceState.idle);
    voice.dispose();
    client.dispose();
  });

  testWidgets('a failed upload keeps the file for retry', (tester) async {
    await tester.runAsync(() async {
      final capture = FakeCapture();
      supportVoiceCapture = () => capture;
      final client = testClient((_) async => jsonResponse({}, 500));
      final voice = SupportVoiceController(client, (_) async {});
      await voice.start();
      await voice.send();
      expect(voice.failed, isTrue);
      expect(voice.canRetry, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SupportVoicePanel(voice: voice, copy: SupportCopy('en')),
          ),
        ),
      );
      expect(
        find.text('Could not send the voice note. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
      await voice.cancel();
      expect(File(capture.path!).existsSync(), isFalse);
      await tester.pumpWidget(const SizedBox());
      voice.dispose();
      client.dispose();
    });
  });

  testWidgets('recording row shows the timer and both actions', (tester) async {
    supportVoiceCapture = () => FakeCapture();
    final client = testClient((_) async => jsonResponse({}));
    final voice = SupportVoiceController(client, (_) async {});
    await tester.runAsync(voice.start);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SupportVoicePanel(voice: voice, copy: SupportCopy('fr')),
        ),
      ),
    );
    expect(find.text('0:00 / 5:00'), findsOneWidget);
    expect(find.text('Annuler'), findsOneWidget);
    expect(find.text('Envoyer'), findsOneWidget);
    expect(find.bySemanticsLabel('Annuler l’enregistrement'), findsOneWidget);
    expect(find.bySemanticsLabel('Envoyer le message vocal'), findsOneWidget);
    for (final button in [find.byType(TextButton), find.byType(FilledButton)]) {
      expect(tester.getSize(button).height, 48);
      expect(
        tester
            .getSize(
              find.descendant(of: button, matching: find.byType(Material)),
            )
            .height,
        32,
      );
    }
    await tester.runAsync(voice.cancel);
    await tester.pumpWidget(const SizedBox());
    voice.dispose();
    client.dispose();
  });

  testWidgets('a voice note bubble waits with flat bars until loaded', (
    tester,
  ) async {
    final client = testClient((_) async => jsonResponse({}));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SupportVoiceNote(
            client: client,
            file: SupportAttachment.fromJson(audioStatus('scanning')),
            copy: SupportCopy('en'),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Play voice note'), findsOneWidget);
    final bars = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(Row).at(1),
            matching: find.byType(Container),
          ),
        )
        .toList();
    expect(bars, hasLength(22));
    expect(find.text('0:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
  testWidgets('system back cancels a recording and stays in the thread', (
    tester,
  ) async {
    final capture = HeldCapture();
    supportVoiceCapture = () => capture;
    final client = testClient((request) async {
      if (request.url.path.endsWith('/conversations'))
        return jsonResponse({'items': [], 'total_unread_count': 0});
      return jsonResponse({});
    });
    await tester.pumpWidget(
      MaterialApp(home: StackshiftMessengerView(client: client)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ask a question'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Record a voice note'));
    await tester.pump();
    expect(find.bySemanticsLabel('Cancel recording'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(capture.stopped, isTrue);
    expect(capture.disposed, isTrue);
    expect(find.bySemanticsLabel('Cancel recording'), findsNothing);
    expect(find.byTooltip('Record a voice note'), findsOneWidget);
    expect(find.text('Ask a question'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Ask a question'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  });
}
