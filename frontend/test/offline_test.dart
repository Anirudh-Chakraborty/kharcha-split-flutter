import 'package:material_ui/material_ui.dart';
import 'package:kharcha/features/offline/view.dart';

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/auth/state.dart';
import 'package:kharcha/features/groups/repository.dart';
import 'package:kharcha/features/bills/draft.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('cached draft survives offline restart, retries once under its owner and keeps rejected bills', () async {
    FlutterSecureStorage.setMockInitialValues({});
    var status = 200;
    final requests = <String>[];
    final client = MockClient((r) async {
      if (r.url.path.endsWith('/login')) {
        final id = jsonDecode(r.body)['id'];
        return Response(
          jsonEncode({
            'user': {'id': id, 'fullName': 'Test'},
            'accessToken': id,
            'refreshToken': 'r',
          }),
          200,
        );
      }
      if (r.url.path.endsWith('/g') && status == 200) {
        return Response(
          '{"groupId":"g","groupName":"Trip","admin":true,"members":[{"id":"a","fullName":"Test","self":true,"admin":true},{"id":"b","fullName":"Other","self":false,"admin":false}]}',
          200,
        );
      }
      if (status == 0) throw ClientException('offline');
      expect(r.url.path, '/api/groups/g/bills/sync');
      expect(r.headers['Authorization'], 'Bearer a');
      requests.add(r.body);
      return Response(r.body, status);
    });
    AuthRepository start() =>
        AuthRepository(Api(client), const FlutterSecureStorage());
    final repo = start();
    await repo.authenticate('login', {'id': 'a'});
    final groups = GroupRepository(AuthState(repo));
    await groups.details('g');
    status = 0;
    final draft = Draft(await groups.details('g'), null)..amount = '1.01';
    draft.fields['description'] = 'Tea';
    final body = draft.payload();
    await repo.outbox!.enqueue('g', 'Trip', body);
    expect(await repo.outbox!.sync(), false);
    final reopened = start();
    expect(await reopened.restore(), 'Test');
    await reopened.outbox!.sync();
    expect(reopened.outbox!.items[draft.id]?['state'], 'Pending');
    await reopened.authenticate('login', {'id': 'b'});
    await reopened.outbox!.sync();
    expect(reopened.outbox!.items, isEmpty);
    await reopened.authenticate('login', {'id': 'a'});
    final box = reopened.outbox!;
    status = 503;
    expect(await box.sync(), false);
    status = 200;
    expect(await box.sync(), true);
    expect(await box.sync(), false);
    expect(requests, [jsonEncode(body), jsonEncode(body)]);
    expect(box.items[draft.id]?['state'], 'Synchronized');
    await box.enqueue('g', 'Trip', {...body, 'id': 'bad'});
    status = 400;
    await box.sync();
    expect(box.items['bad']?['state'], 'Failed');
    await box.discard('bad');
    expect(box.items.containsKey('bad'), false);
  });

  testWidgets('queue shows pending debt separately and confirms discard', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final repo = AuthRepository(
      Api(MockClient((_) async => Response('{}', 503))),
      const FlutterSecureStorage(),
    )..bind('a');
    final box = repo.outbox!;
    await box.enqueue('g', 'Travel', {
      'id': 'x',
      'description': 'Tea',
      'date': '2026-12-30',
      'amountPaise': 101,
    });
    tester.view.physicalSize = const Size(390, 884);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: QueuePage(box, () {})));
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('₹1.01'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(box.items, isNotEmpty);
    await tester.tap(find.text('Discard').last);
    await tester.pumpAndSettle();
    expect(find.text('No saved bills'), findsOneWidget);
  });
}
