import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kharcha/main.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/auth/state.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const session =
      '{"accessToken":"a","refreshToken":"r","user":{"fullName":"Sam"}}';
  const stored = {'kharcha.session': '{"access":"expired","refresh":"old"}'};
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  AuthState state(MockClientHandler handler) => AuthState(
    AuthRepository(
      Api(
        MockClient((r) async {
          if (r.url.path == '/health') return http.Response('OK', 200);
          return handler(r);
        }),
      ),
      const FlutterSecureStorage(),
    ),
  );

  test('expired access rotates then logout uses new token', () async {
    FlutterSecureStorage.setMockInitialValues({...stored});
    final calls = <String>[];
    final auth = state((r) async {
      calls.add(r.url.pathSegments.last);
      if (calls.last == 'me') return http.Response('', 401);
      if (calls.last == 'logout') {
        expect(jsonDecode(r.body)['refreshToken'], 'r');
        return http.Response('', 204);
      }
      return http.Response(session, 200);
    });
    await auth.submit();
    expect(auth.screen, Screen.account);
    await auth.submit();
    expect(auth.screen, Screen.welcome);
    expect(await auth.repo.restore(), isNull);
    expect(calls, ['me', 'refresh', 'logout']);
  });
  test('expired refresh clears storage', () async {
    FlutterSecureStorage.setMockInitialValues({...stored});
    final auth = state((r) async => http.Response('', 401));
    await auth.submit();
    expect(auth.screen, Screen.login);
    expect(await auth.repo.restore(), isNull);
  });
  test('network failure keeps session for retry', () async {
    FlutterSecureStorage.setMockInitialValues({...stored});
    var failed = true;
    final auth = state((r) async {
      if (failed) throw http.ClientException('offline');
      return http.Response('{"fullName":"Sam"}', 200);
    });
    await auth.submit();
    expect(auth.message, isNotNull);
    failed = false;
    await auth.submit();
    expect(auth.name, 'Sam');
  });
  test('verification pending, login failure and retry', () async {
    int status = 202;
    final auth = state((r) async => http.Response(session, status));
    auth.go(Screen.register);
    await auth.submit();
    expect(auth.screen, Screen.verify);
    auth.go(Screen.login);
    status = 401;
    await auth.submit();
    expect(auth.message, contains('incorrect'));
    status = 200;
    await auth.submit();
    expect(auth.screen, Screen.account);
  });
  testWidgets('welcome, registration validation, protected shell and logout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 884);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = state((r) async => http.Response(session, 200));
    await tester.pumpWidget(Kharcha(auth));
    expect(find.text('Kharcha'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final target = find.text(label).last;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('Create account');
    await tap('Create Account');
    expect(find.text('Enter Email'), findsOneWidget);
    final values = [
      'Sam',
      'sam@example.org',
      'examplePassword',
      'examplePassword',
    ];
    for (var i = 0; i < 4; i++) {
      await tester.enterText(find.byType(TextFormField).at(i), values[i]);
    }
    await tap('Create Account');
    expect(auth.screen, Screen.verify);
    await tap('Resend verification code');
    await auth.submit({'email': values[1]});
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'code');
    await tester.enterText(find.byType(TextFormField).last, values[2]);
    await tap('Verify email');
    expect(auth.screen, Screen.login);
    expect(find.text('Continue with Google'), findsOneWidget);
    await auth.submit({'email': values[1], 'password': values[2]});
    await tester.pumpAndSettle();
    await tap('Profile');
    expect(find.text('Sam'), findsOneWidget);
    await tap('Sign out');
    await tap('Sign out');
    expect(find.text('Create account'), findsOneWidget);
  });
  testWidgets('narrow recovery flow returns to login', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = state((r) async => http.Response('', 202));
    await tester.pumpWidget(Kharcha(auth));
    await tester.pump(const Duration(seconds: 1));
    auth.go(Screen.login);
    await tester.pumpAndSettle();
    final link = find.text('Forgot password?');
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(auth.screen, Screen.forgot);
    await auth.submit({'email': 'test@example.org'});
    await tester.pumpAndSettle();
    expect(find.text('Recovery code'), findsOneWidget);
    await auth.submit({'token': 'code', 'password': 'examplePassword'});
    await tester.pumpAndSettle();
    expect(auth.screen, Screen.login);
  });
}
