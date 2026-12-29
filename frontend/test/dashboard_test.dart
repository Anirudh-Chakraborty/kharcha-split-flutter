import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/auth/state.dart';
import 'package:kharcha/features/dashboard/dashboard.dart';
import 'package:kharcha/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const profile = '{"fullName":"Sam Green","email":"sam@example.org"}';
  const empty =
      '{"owePaise":0,"owedPaise":0,"netPaise":0,"groups":[],"debts":[],"pending":[]}';
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues({
      'kharcha.session': '{"access":"a","refresh":"r"}',
    }),
  );

  Future<void> launch(WidgetTester t, MockClientHandler handler) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final client = MockClient((r) async {
      if (r.url.path.endsWith('/me')) return http.Response(profile, 200);
      expect(r.url.path, anyOf('/api/dashboard', '/api/groups/g'));
      expect(r.headers['Authorization'], 'Bearer a');
      return handler(r);
    });
    await t.pumpWidget(
      Kharcha(
        AuthState(AuthRepository(Api(client), const FlutterSecureStorage())),
      ),
    );
    await t.pump(const Duration(seconds: 1));
    await t.pump();
  }

  test('exact Indian currency', () {
    expect(rupees(-123456789), '−₹12,34,567.89');
    expect(rupees(1), '₹0.01');
  });

  testWidgets(
    'restored session, loading, server error, retry and empty groups',
    (t) async {
      final response = Completer<http.Response>();
      int calls = 0;
      await launch(
        t,
        (_) => calls++ == 0
            ? response.future
            : Future.value(http.Response(empty, 200)),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      response.complete(http.Response('private error', 500));
      await t.pumpAndSettle();
      expect(find.textContaining('private error'), findsNothing);
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.text('No outstanding debts.'), findsOneWidget);
      for (final title in [
        'Groups',
        'Add Bill',
        'Activity',
        'Profile',
        'Home',
      ]) {
        await t.tap(find.text(title).last);
        await t.pumpAndSettle();
        expect(
          find.text(switch (title) {
            'Groups' => 'Join via Code',
            'Add Bill' => 'Create or join a group before adding a bill.',
            'Activity' => 'Pending Confirmations',
            'Profile' => 'sam@example.org',
            _ => 'Outstanding Debts',
          }),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets(
    'group selection and pending confirmation stay separate from balances',
    (t) async {
      final body = jsonDecode(empty);
      body['owedPaise'] = 101;
      body['netPaise'] = 101;
      body['groups'] = [
        {'groupId': 'g', 'groupName': 'Trip'},
      ];
      final row = {
        'groupId': 'g',
        'personId': 'p',
        'personName': 'Lee',
        'amountPaise': 101,
      };
      body['debts'] = [row];
      body['pending'] = [
        {...row, 'incoming': true, 'amountPaise': 50},
      ];
      await launch(t, (request) async {
        if (request.url.path.endsWith('/groups/g')) {
          return http.Response(
            jsonEncode({
              'groupId': 'g',
              'groupName': 'Trip',
              'admin': true,
              'members': [
                {'id': 'a', 'fullName': 'Lee', 'self': true, 'admin': true},
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode(body), 200);
      });
      await t.pumpAndSettle();
      expect(find.text('₹1.01'), findsOneWidget);
      expect(find.textContaining('₹0.50'), findsOneWidget);
      await t.tap(find.text('Add Bill').last);
      await t.pumpAndSettle();
      expect(find.textContaining('Selected Trip'), findsNothing);
      await t.tap(find.text('Trip'));
      await t.pumpAndSettle();
      expect(find.text('Amount (₹)'), findsOneWidget);
      expect(find.text('Split preview'), findsOneWidget);
    },
  );
  test('dashboard retries with a rotated session after expiry', () async {
    final paths = <String>[];
    final auth = AuthState(
      AuthRepository(
        Api(
          MockClient((r) async {
            paths.add(r.url.path);
            if (r.url.path == '/api/auth/refresh') {
              return http.Response(
                jsonEncode({
                  'user': jsonDecode(profile),
                  'accessToken': 'new',
                  'refreshToken': 'rotated',
                }),
                200,
              );
            }
            if (r.headers['Authorization'] == 'Bearer new') {
              return http.Response(empty, 200);
            }
            return http.Response('', 401);
          }),
        ),
        const FlutterSecureStorage(),
      ),
    )..screen = Screen.account;
    expect((await DashboardRepository(auth).load()).debts, isEmpty);
    expect(paths, [
      '/api/dashboard',
      '/api/auth/me',
      '/api/auth/refresh',
      '/api/dashboard',
    ]);
  });
}
