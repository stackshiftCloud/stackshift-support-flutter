import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';

void main() {
  test(
    'uploads checksum-bound bytes without bearer, completes scan and downloads authenticated',
    () async {
      final calls = <String>[];
      final progress = <double>[];
      final bytes = Uint8List.fromList(utf8.encode('receipt'));
      final client = testClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (request.url.host == 'objects.example.test') {
          expect(request.headers.containsKey('Authorization'), isFalse);
          expect(request.followRedirects, isFalse);
          expect(request.bodyBytes, bytes);
          return jsonResponse({});
        }
        expect(request.headers['Authorization'], 'Bearer access');
        if (request.url.path.endsWith('/attachments')) {
          final payload = jsonDecode(request.body);
          expect(payload['sha256'].length, 64);
          expect(payload['byte_size'], bytes.length);
          return jsonResponse({
            'id': 'file',
            'upload': {
              'url': 'https://objects.example.test/receipt',
              'method': 'PUT',
              'headers': {
                'Content-Type': ['text/plain'],
              },
            },
          });
        }
        if (request.url.path.endsWith('/complete')) return jsonResponse({});
        if (request.url.path.endsWith('/status'))
          return jsonResponse({
            'id': 'file',
            'filename': 'receipt.txt',
            'state': 'scanning',
            'byte_size': bytes.length,
            'declared_content_type': 'text/plain',
          });
        return jsonResponse({'download': true});
      });
      final file = await client.uploadBytes(
        'receipt.txt',
        'text/plain',
        bytes,
        onProgress: progress.add,
      );
      expect(file.state, 'scanning');
      expect(progress.last, 1);
      expect(calls, [
        'POST /support/native/v1/attachments',
        'PUT /receipt',
        'POST /support/native/v1/attachments/file/complete',
        'GET /support/native/v1/attachments/file/status',
      ]);
      expect(await client.downloadAttachment('file'), isNotEmpty);
      client.dispose();
    },
  );
  test('blocks disallowed and oversized files before reservation', () async {
    final client = testClient(
      (_) async => throw StateError('must not request'),
    );
    await expectLater(
      client.uploadBytes('bad.exe', 'application/octet-stream', Uint8List(1)),
      throwsA(isA<SupportRequestException>()),
    );
    await expectLater(
      client.uploadBytes(
        'big.txt',
        'text/plain',
        Uint8List(10 * 1024 * 1024 + 1),
      ),
      throwsA(isA<SupportRequestException>()),
    );
    client.dispose();
  });
}
