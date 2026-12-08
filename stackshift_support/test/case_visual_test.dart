import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stackshift_support/stackshift_support.dart';
import 'package:stackshift_support/src/case_view.dart';
import 'package:stackshift_support/src/ui.dart';
import 'cases_test.dart' show caseJson;
import 'fixture.dart';

void main() {
  for (final width in [320.0, 768.0]) {
    for (final dark in [false, true]) {
      testWidgets('case French ${width.toInt()} ${dark ? 'dark' : 'light'}', (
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
        });
        final fixture = caseJson();
        (fixture['confirmations'] as List).first['arguments'] = {
          'subscription':
              'Abonnement professionnel avec une description suffisamment longue pour vérifier le retour à la ligne',
          'enabled': true,
        };
        final client = testClient((_) async => jsonResponse(fixture));
        final controller = SupportConversationController(client, 'a');
        await controller.refreshCase();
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
              home: SupportLocale(
                languageCode: 'fr',
                builder: (_) => Scaffold(
                  body: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: SupportCaseView(
                        controller: controller,
                        language: 'fr',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Confirmer cette action'), findsOneWidget);
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            '../../../research/support-agentic-implementation-2026-10-09/evidence/mobile-case-flutter-fr-${width.toInt()}-${dark ? 'dark' : 'light'}.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        client.dispose();
      });
    }
  }
}
