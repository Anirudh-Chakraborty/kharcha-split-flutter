import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/auth/state.dart';
import 'package:kharcha/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  AuthState start(MockClientHandler handler) => AuthState(
    AuthRepository(Api(MockClient(handler)), const FlutterSecureStorage()),
  );
  testWidgets('cold process recovers through anonymous health checks', (
    t,
  ) async {
    var count = 0;
    final auth = start((r) async {
      expect(r.method, 'GET');
      expect(r.url.path, '/health');
      expect(r.headers.containsKey('Authorization'), isFalse);
      return ++count == 1 ? http.Response('', 503) : http.Response('OK', 200);
    });
    await t.pumpWidget(Kharcha(auth));
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(find.text('Connecting to Kharcha servers…'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(auth.screen, Screen.welcome);
    expect(count, 2);
  });
  testWidgets('hung check stops at 120 seconds and manual retry succeeds', (
    t,
  ) async {
    final pending = Completer<http.Response>();
    var count = 0;
    final auth = start(
      (r) async => ++count == 1 ? pending.future : http.Response('OK', 200),
    );
    await t.pumpWidget(Kharcha(auth));
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(seconds: 119));
    expect(auth.busy, isTrue);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    pending.complete(http.Response('', 503));
    await t.pump(const Duration(seconds: 4));
    expect(auth.screen, Screen.welcome);
    expect(count, 2);
  });
  test('offline keeps cached identity and tokens', () async {
    const raw =
        '{"access":"a","refresh":"r","user":{"id":"u","fullName":"Sam"}}';
    FlutterSecureStorage.setMockInitialValues({AuthRepository.key: raw});
    final auth = start((r) async => throw http.ClientException('offline'));
    await auth.submit();
    expect(auth.screen, Screen.account);
    expect(auth.repo.outbox?.owner, 'u');
    expect(await auth.repo.storage.read(key: AuthRepository.key), raw);
  });
  test('network and unreadable session have distinct messages', () async {
    final auth = start((r) async => throw http.ClientException('offline'));
    await auth.submit();
    expect(auth.message, contains('network'));
    FlutterSecureStorage.setMockInitialValues({AuthRepository.key: 'invalid'});
    await auth.submit();
    expect(auth.message, contains('secure storage'));
  });
  test('failed financial POST is sent once', () async {
    var calls = 0;
    final api = Api(
      MockClient((r) async {
        calls++;
        return http.Response('', 503);
      }),
    );
    await expectLater(
      api.call('../groups/g/bills', body: {}),
      throwsA(isA<Failure>()),
    );
    expect(calls, 1);
  });
}
