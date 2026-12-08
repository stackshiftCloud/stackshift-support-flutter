import 'dart:async';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'client.dart';
import 'models.dart';
import 'transport.dart';

const supportVoiceNoteType = 'audio/mp4';
const supportVoiceNoteLimit = Duration(minutes: 5);

const supportFileTypes = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'pdf': 'application/pdf',
  'txt': 'text/plain',
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
};

class SupportUpload {
  SupportUpload(this.filename);
  final String filename;
  String? id;
  double progress = 0;
  String state = 'uploading';
  Object? error;
}

extension SupportFiles on StackshiftSupportClient {
  Future<SupportAttachment> uploadBytes(
    String filename,
    String contentType,
    Uint8List bytes, {
    void Function(double)? onProgress,
    void Function(String)? onReserved,
    Future<void>? cancellation,
    bool audio = false,
  }) async {
    if (bytes.isEmpty ||
        bytes.length > 10 * 1024 * 1024 ||
        !(audio
            ? contentType == supportVoiceNoteType
            : supportFileTypes.containsValue(contentType))) {
      throw const SupportRequestException(422, 'invalid_attachment');
    }
    final epoch = generation;
    final reservation = await reserveAttachment(
      filename,
      contentType,
      bytes.length,
      sha256.convert(bytes).toString(),
      cancellation: cancellation,
      audio: audio,
    );
    assertGeneration(epoch);
    final id = reservation['id'] as String;
    onReserved?.call(id);
    final upload = reservation['upload'] as Map<String, dynamic>;
    final url = Uri.parse(upload['url'] as String);
    validateSupportUrl(url);
    if (upload['method'] != 'PUT')
      throw const SupportRequestException(422, 'invalid_upload');
    final abort = Completer<void>();
    cancellation?.then((_) {
      if (!abort.isCompleted) abort.complete();
    });
    final req =
        http.AbortableStreamedRequest('PUT', url, abortTrigger: abort.future)
          ..followRedirects = false
          ..contentLength = bytes.length;
    for (final entry in (upload['headers'] as Map<String, dynamic>).entries) {
      if ([
        'host',
        'content-length',
        'authorization',
        'cookie',
      ].contains(entry.key.toLowerCase()))
        continue;
      req.headers[entry.key] = (entry.value as List).join(',');
    }
    var transferred = 0;
    final response = sendRaw(req, abort, epoch);
    Future<void> writeBytes() async {
      const chunkSize = 64 * 1024;
      await req.sink.addStream(
        Stream<List<int>>.fromIterable([
          for (var start = 0; start < bytes.length; start += chunkSize)
            Uint8List.sublistView(
              bytes,
              start,
              (start + chunkSize).clamp(0, bytes.length),
            ),
        ]).map((chunk) {
          assertGeneration(epoch);
          transferred += chunk.length;
          onProgress?.call(transferred / bytes.length);
          return chunk;
        }),
      );
      await req.sink.close();
    }

    try {
      final results = await Future.wait<Object?>([
        response,
        writeBytes(),
      ], eagerError: true);
      final result = results.first as http.Response;
      if (result.statusCode < 200 || result.statusCode >= 300)
        throw SupportRequestException(result.statusCode);
      onProgress?.call(1);
      await completeAttachment(id, cancellation: cancellation, audio: audio);
      assertGeneration(epoch);
      return attachmentStatus(id, cancellation: cancellation);
    } catch (_) {
      if (!abort.isCompleted) abort.complete();
      rethrow;
    }
  }

  Future<SupportAttachment> readyAttachment(
    String id, {
    Future<void>? cancellation,
    Duration interval = const Duration(milliseconds: 1500),
    Duration timeout = const Duration(minutes: 3),
  }) async {
    final epoch = generation;
    final deadline = DateTime.now().add(timeout);
    var cancelled = false;
    cancellation?.then((_) => cancelled = true);
    while (true) {
      final file = await attachmentStatus(id, cancellation: cancellation);
      assertGeneration(epoch);
      if (file.ready) return file;
      if (!['reserved', 'uploaded', 'scanning'].contains(file.state) ||
          DateTime.now().isAfter(deadline))
        throw SupportRequestException(422, 'attachment_${file.state}');
      await Future<void>.delayed(interval);
      if (cancelled) throw const SupportRequestException(499, 'cancelled');
      assertGeneration(epoch);
    }
  }

  Future<Uint8List> downloadAttachment(String id) async => (await responseFor(
    'GET',
    '/attachments/${Uri.encodeComponent(id)}',
  )).bodyBytes;
}

Future<PlatformFile?> pickSupportFile() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: supportFileTypes.keys.toList(),
    withData: false,
    withReadStream: true,
  );
  return result?.files.single;
}

Future<Uint8List> supportFileBytes(PlatformFile file) async {
  if (file.size <= 0 || file.size > 10 * 1024 * 1024)
    throw const SupportRequestException(422, 'invalid_attachment');
  if (file.bytes != null) return file.bytes!;
  final builder = BytesBuilder(copy: false);
  final stream = file.readStream;
  if (stream == null)
    throw const SupportRequestException(422, 'unreadable_attachment');
  await for (final chunk in stream) {
    builder.add(chunk);
    if (builder.length > 10 * 1024 * 1024)
      throw const SupportRequestException(422, 'invalid_attachment');
  }
  return builder.takeBytes();
}

Future<void> saveSupportFile(
  StackshiftSupportClient client,
  SupportAttachment file,
) async {
  final epoch = client.generation;
  final bytes = await client.downloadAttachment(file.id);
  client.assertGeneration(epoch);
  final safeName = file.filename
      .split(RegExp(r'[/\\]'))
      .last
      .replaceAll(RegExp(r'[\x00-\x1f]'), '_');
  await FilePicker.platform.saveFile(fileName: safeName, bytes: bytes);
}
