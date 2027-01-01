import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/auth/state.dart';
import 'package:kharcha/features/dashboard/payments.dart';
import 'package:kharcha/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('payment precision', () {
    expect(parsePayment('1.01'), 101);
    expect(parsePayment('0.001'), isNull);
    expect(parsePayment('1e2'), isNull);
  });
  testWidgets('explicit declaration and rejection with mock HTTP', (t) async {
    t.view.physicalSize = const Size(390, 884);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const font = String.fromEnvironment('CAPTURE_FONT');
    if (font.isNotEmpty) {
      final loader = FontLoader('Roboto')
        ..addFont(
          Future.value(ByteData.sublistView(File(font).readAsBytesSync())),
        );
      await loader.load();
    }
    final key = GlobalKey();
    Future<void> capture(String name) async {
      if (font.isEmpty) return;
      await t.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('../design/screenshots/phase6/$name.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    FlutterSecureStorage.setMockInitialValues({
      'kharcha.session': '{"access":"a","refresh":"r"}',
    });
    final writes = <Data>[];
    final client = MockClient((r) async {
      if (r.url.path == '/health') return http.Response('OK', 200);
      if (r.method == 'POST') {
        writes.add(jsonDecode(r.body));
        if (writes.length == 1) throw http.ClientException('lost response');
        return http.Response('{}', 200);
      }
      final path = r.url.path;
      if (path.endsWith('/me')) {
        return http.Response(
          '{"fullName":"Sam Green","email":"sam@example.org"}',
          200,
        );
      }
      if (path.endsWith('/settlements')) {
        return http.Response('{"payments":[]}', 200);
      }
      if (path.contains('receiving-upi')) {
        return http.Response('{"upiId":"example@bank"}', 200);
      }
      return http.Response(
        '{"owePaise":84000,"owedPaise":25000,"netPaise":-59000,"groups":[{"groupId":"g","groupName":"Coorg Weekend"}],"debts":[{"groupId":"g","personId":"b","personName":"Vikram Rao","amountPaise":-84000}],"pending":[{"id":"p","groupId":"g","personId":"c","personName":"Rahul","amountPaise":25000,"incoming":true}]}',
        200,
      );
    });
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Kharcha(
          AuthState(AuthRepository(Api(client), const FlutterSecureStorage())),
        ),
      ),
    );
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    Future<void> tap(String s) async {
      final target = find.text(s).last;
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap('Settle Up');
    await capture('overview');
    await tap('Settle');
    await capture('options');
    await t.enterText(find.byType(TextFormField), '120.50');
    await tap('Pay via UPI');
    await capture('handoff');
    await tap('Already sent');
    await capture('sent');
    expect(writes, isEmpty);
    await tap('Mark as paid');
    expect(writes.length, 2);
    expect(writes.first, writes.last);
    expect(writes.first['amountPaise'], 12050);
    await tap('Rahul');
    await capture('receipt');
    await tap('Reject');
    await tap('Amount does not match');
    await capture('reject');
    await tap('Confirm Rejection');
    expect(writes.last['status'], 'REJECTED');
  });
}
