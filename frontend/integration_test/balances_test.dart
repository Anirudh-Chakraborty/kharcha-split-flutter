import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kharcha/main.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/auth/state.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Home, consolidated, group and individual balances', (t) async {
    FlutterSecureStorage.setMockInitialValues({
      'kharcha.session': '{"access":"a","refresh":"r"}',
    });
    final client = MockClient((r) async {
      final pair = {
        'groupId': 'g',
        'personId': 'p',
        'personName': 'Anya',
        'amountPaise': -29499,
      };
      final body = switch (r.url.path) {
        '/api/auth/me' => {'fullName': 'Sam Green', 'email': 'sam@example.org'},
        '/api/groups/g' => {
          'groupId': 'g',
          'groupName': 'Weekend trip',
          'admin': true,
          'members': [
            {'id': 'a', 'fullName': 'Sam Green', 'self': true, 'admin': true},
          ],
        },
        '/api/groups/g/balances/p' => {
          ...pair,
          'entries': [
            {
              'description': 'Confirmed repayment',
              'kind': 'CONFIRMED',
              'entryDate': '2026-12-29',
              'delta': 501,
            },
            {
              'description': 'Breakfast',
              'kind': 'BILL',
              'entryDate': '2026-12-28',
              'delta': 20000,
            },
            {
              'description': 'Train tickets',
              'kind': 'BILL',
              'entryDate': '2026-12-27',
              'delta': -50000,
            },
          ],
        },
        '/api/dashboard' || '/api/balances' || '/api/groups/g/balances' => {
          'owePaise': 29499,
          'owedPaise': 3333,
          'netPaise': -26166,
          'groups': [
            {'groupId': 'g', 'groupName': 'Weekend trip'},
          ],
          'debts': [
            pair,
            {
              ...pair,
              'personId': 'c',
              'personName': 'Chirag',
              'amountPaise': 3333,
            },
          ],
          'pending': [
            {...pair, 'incoming': false, 'amountPaise': 700},
          ],
        },
        _ => throw StateError(r.url.path),
      };
      return http.Response(jsonEncode(body), 200);
    });
    await t.pumpWidget(
      Kharcha(
        AuthState(AuthRepository(Api(client), const FlutterSecureStorage())),
      ),
    );
    await t.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await t.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap(find.text('Balances'));
    expect(find.text('Consolidated Balances'), findsOneWidget);
    await binding.takeScreenshot('consolidated');
    await tap(find.text('Anya').first);
    expect(find.text('You owe · ₹294.99'), findsOneWidget);
    expect(find.text('Confirmed repayment'), findsOneWidget);
    expect(find.text('−₹500'), findsOneWidget);
    await binding.takeScreenshot('individual');
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(find.text('Groups').last);
    await tap(find.text('Weekend trip').first);
    await tap(find.byTooltip('Group Balances'));
    expect(find.text('Group Balances'), findsOneWidget);
    await binding.takeScreenshot('group-balances');
  });
}
