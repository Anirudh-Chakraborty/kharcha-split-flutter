import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/auth/state.dart';
import 'package:kharcha/features/dashboard/dashboard.dart';
import 'package:kharcha/features/dashboard/widget_preview.dart';
import 'package:kharcha/features/groups/repository.dart';
import 'package:kharcha/features/groups/view.dart';
import 'package:kharcha/features/offline/view.dart';
import 'package:kharcha/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final family in ['Inter', 'Manrope', 'MaterialIcons']) {
      final loader = FontLoader(family);
      if (family == 'MaterialIcons') {
        loader.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      } else {
        for (final weight in [
          if (family == 'Inter') ...[400, 500],
          600,
          700,
        ]) {
          loader.addFont(rootBundle.load('assets/fonts/$family-$weight.ttf'));
        }
      }
      await loader.load();
    }
  });
  testWidgets('Phase 9 screen inventory', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 884);
    addTearDown(t.view.reset);
    final dashboard = {
      'owePaise': 84000,
      'owedPaise': 25000,
      'netPaise': -59000,
      'groups': [
        {'groupId': 'g', 'groupName': 'Coorg Weekend'},
      ],
      'debts': [
        {
          'groupId': 'g',
          'personId': 'b',
          'personName': 'Vikram Rao',
          'amountPaise': -84000,
        },
        {
          'groupId': 'g',
          'personId': 'c',
          'personName': 'Rahul',
          'amountPaise': 25000,
        },
      ],
      'pending': [
        {
          'id': 'p',
          'groupId': 'g',
          'personId': 'c',
          'personName': 'Rahul',
          'amountPaise': 25000,
          'incoming': true,
        },
      ],
    };
    final group = {
      'groupId': 'g',
      'groupName': 'Coorg Weekend',
      'admin': true,
      'code': 'TEST-4829',
      'link': 'https://example.org',
      'members': [
        for (final (id, name) in [
          ('a', 'Sam Green'),
          ('b', 'Vikram Rao'),
          ('c', 'Rahul'),
        ])
          {'id': id, 'fullName': name, 'admin': id == 'a', 'self': id == 'a'},
      ],
    };
    final bill = {
      'description': 'Dinner',
      'amountPaise': 252000,
      'creatorId': 'a',
      'payerId': 'b',
      'payerName': 'Vikram Rao',
      'date': '2026-12-29',
      'method': 'EQUAL',
      'participants': [
        for (final m in group['members'] as List)
          {'name': m['fullName'], 'id': m['id'], 'amountPaise': 84000},
      ],
    };
    final client = MockClient((r) async {
      if (r.url.path == '/health') return http.Response('OK', 200);
      final path = r.url.path.contains('receiving-upi')
          ? 'receiving-upi'
          : r.url.path.split('/').last;
      return http.Response(
        jsonEncode(switch (path) {
          'me' => {'fullName': 'Sam Green', 'email': 'sam@example.org'},
          'groups' || 'g' => group,
          'bills' => {
            'bills': [bill],
          },
          'b' => {
            'personName': 'Vikram Rao',
            'amountPaise': -84000,
            'entries': [
              {
                'description': 'Dinner',
                'delta': -84000,
                'entryDate': '2026-12-29',
                'kind': 'BILL',
              },
            ],
          },
          'inbox' => {
            'pushEnabled': false,
            'events': [
              {
                'id': '1',
                'kind': 'Bill edited',
                'actor': 'Asha',
                'groupName': 'Coorg Weekend',
                'amountPaise': 252000,
                'occurredAt': '2026-12-29T12:30:00Z',
                'seen': false,
              },
            ],
          },
          'settlements' => {'payments': []},
          'receiving-upi' => {'upiId': 'example@bank'},
          'p' => {},
          _ => dashboard,
        }),
        200,
      );
    });
    AuthState state() =>
        AuthState(AuthRepository(Api(client), const FlutterSecureStorage()));
    Future<void> shot(int i) async {
      await t.pump();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../../design/screenshots/phase9/$i.png'),
      );
    }

    Future<void> tap(String label) async {
      final f = find.text(label).last;
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    Future<void> back() async {
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }

    FlutterSecureStorage.setMockInitialValues({});
    final login = state();
    await t.pumpWidget(Kharcha(login));
    await t.pump(const Duration(milliseconds: 150));
    await t.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/logo.png'),
        t.element(find.byType(Scaffold)),
      );
    });
    await t.pump();
    await shot(0);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    await shot(1);
    for (final (i, page) in [
      (2, Screen.login),
      (3, Screen.register),
      (4, Screen.forgot),
    ]) {
      login.go(page);
      await t.pumpAndSettle();
      await shot(i);
    }
    await t.pumpWidget(const SizedBox.shrink());
    FlutterSecureStorage.setMockInitialValues({
      'kharcha.session': '{"access":"a","refresh":"r"}',
    });
    final auth = state();
    await t.pumpWidget(Kharcha(auth));
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    t.view.physicalSize = const Size(390, 1020);
    await t.pumpAndSettle();
    await shot(5);
    t.view.physicalSize = const Size(390, 884);
    await t.pumpAndSettle();
    await tap('Balances');
    await shot(6);
    await tap('Vikram Rao');
    await shot(18);
    await back();
    await back();
    await tap('Groups');
    await shot(8);
    await tap('Add Bill');
    await shot(7);
    await tap('Activity');
    await shot(24);
    await tap('Profile');
    await shot(25);
    await tap('Home');
    await tap('Settle Up');
    await shot(17);
    await tap('Settle');
    await shot(19);
    await t.enterText(find.byType(TextFormField), '120.50');
    await tap('Pay via UPI');
    await shot(20);
    await tap('Already sent');
    await shot(21);
    await back();
    await tap('Rahul');
    await tap('Reject');
    await tap('Amount does not match');
    await shot(23);
    await back();
    await tap('Rahul');
    await tap('Confirm receipt');
    await shot(22);
    await tap('Done');
    await back();
    final theme = Theme.of(t.element(find.byType(NavigationBar)));
    Future<void> show(Widget page) async {
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: page,
          key: UniqueKey(),
        ),
      );
      await t.pumpAndSettle();
    }

    await show(
      WidgetPreview(Dashboard(dashboard), const MethodChannel('preview')),
    );
    await shot(27);
    final local = state().repo..bind('a');
    await local.outbox!.enqueue('g', 'Coorg Weekend', {
      'id': 'x',
      'description': 'Tea',
      'date': '2026-12-30',
      'amountPaise': 101,
    });
    await show(QueuePage(local.outbox!, () {}));
    await shot(26);
    await show(GroupView(GroupRepository(auth), () {}));
    t.view.physicalSize = const Size(390, 985);
    await t.pumpAndSettle();
    await shot(9);
    t.view.physicalSize = const Size(390, 884);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'Coorg Weekend');
    await tap('Create Group');
    await shot(10);
    await tap('Done');
    await tap('Members & Settings');
    await shot(13);
    await back();
    await tap('Balances');
    await shot(12);
    await tap('Expenses');
    await shot(11);
    await tap('Dinner');
    await shot(16);
    await back();
    await tap('Add Bill');
    await t.enterText(find.byType(TextFormField).first, '2520');
    await t.enterText(find.byType(TextFormField).at(1), 'Dinner');
    await shot(14);
    await tap('Configure split');
    await shot(15);
  });
}
