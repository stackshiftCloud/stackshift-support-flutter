import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/stackshift_support.dart';
import 'fixture.dart';

void main() {
  for (final width in [320.0, 390.0, 768.0]) {
    for (final dark in [false, true]) {
      testWidgets('render ${width.toInt()} ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.runAsync(() async {
          final sdk =
              Platform.environment['FLUTTER_ROOT'] ??
              '/opt/homebrew/share/flutter';
          final font = FontLoader('Roboto')
            ..addFont(
              File(
                '$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
              ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
            );
          await font.load();
          final icons = FontLoader('MaterialIcons')
            ..addFont(
              File(
                '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
              ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
            );
          await icons.load();
        });
        final client = testClient((request) async {
          if (request.method == 'PUT') return jsonResponse({});
          if (request.url.path.endsWith('/messages'))
            return jsonResponse({
              'items': [
                messageJson(
                  'one',
                  'Bonjour, pourriez-vous vérifier la livraison de ma commande ?',
                  sequence: 1,
                  author: 'contact',
                ),
                {
                  ...messageJson(
                    'two',
                    'Bien sûr. Nous avons demandé une vérification au transporteur. Vous recevrez une mise à jour ici.',
                    sequence: 2,
                  ),
                  'attachments': [
                    {
                      'id': 'file',
                      'filename': 'delivery-confirmation.pdf',
                      'byte_size': 24000,
                      'state': 'ready',
                      'declared_content_type': 'application/pdf',
                    },
                  ],
                },
                {
                  ...messageJson('three', '', sequence: 3),
                  'redacted_at': '2026-10-09T11:00:00Z',
                },
              ],
            });
          if (request.url.path.endsWith('/conversations'))
            return jsonResponse({
              'items': [conversationJson('a')],
              'total_unread_count': 1,
            });
          return jsonResponse(conversationJson('a'));
        });
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                brightness: dark ? Brightness.dark : Brightness.light,
                fontFamily: 'Roboto',
              ),
              home: StackshiftMessengerView(
                client: client,
                initialConversationId: 'a',
                languageCode: 'fr',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final output = File(
            '../../../research/support-launch-audit-2026-10-09/evidence/sequence-5-flutter-${dark ? 'dark' : 'light'}-${width.toInt()}.png',
          );
          await output.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox());
        client.dispose();
      });
    }
  }

  testWidgets('render empty conversation 390 light and dark', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      final sdk =
          Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter';
      final font = FontLoader('Roboto')
        ..addFont(
          File(
            '$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
          ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
        );
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          File(
            '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
        );
      await icons.load();
    });

    for (final dark in [false, true]) {
      final client = testClient((request) async {
        if (request.url.path.endsWith('/messages'))
          return jsonResponse({'items': []});
        return jsonResponse(conversationJson('new_empty'));
      });
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              brightness: dark ? Brightness.dark : Brightness.light,
              fontFamily: 'Roboto',
            ),
            home: StackshiftMessengerView(
              client: client,
              initialConversationId: 'new_empty',
              languageCode: 'en',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final output = File(
          '../../../research/support-launch-audit-2026-10-09/evidence/sequence-5-flutter-${dark ? 'dark' : 'light'}-empty-390.png',
        );
        await output.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      await tester.pumpWidget(const SizedBox());
      client.dispose();
    }
  });
}
