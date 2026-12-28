import 'package:kharcha/features/auth/state.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_test/flutter_test.dart';
import 'package:kharcha/features/groups/repository.dart';
import 'package:kharcha/features/groups/view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kharcha/features/auth/repository.dart';

class TestGroups implements GroupRepository {
  @override
  final auth = AuthState(
    AuthRepository(Api(http.Client()), const FlutterSecureStorage()),
  );
  int attempts = 0;
  @override
  Future<Preview> preview(String input) async => Preview({
    'groupName': 'Trip',
    'creatorName': 'Admin',
    'memberCount': 1,
  }, input);
  @override
  Future<Group> join(Preview p) async {
    if (++attempts == 1) throw const Failure(409, 'Please retry');
    return Group({
      'groupId': 'id',
      'groupName': 'Trip',
      'admin': false,
      'members': [],
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'preview resets on edit, retry joins once and refreshes dashboard',
    (t) async {
      t.view.physicalSize = const Size(340, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      int refresh = 0;
      final groups = TestGroups();
      await t.pumpWidget(
        MaterialApp(home: GroupView(groups, () => refresh++, join: true)),
      );
      final field = find.byType(TextField).first;
      await t.enterText(field, 'first');
      await t.tap(find.text('Preview Group'));
      await t.pumpAndSettle();
      expect(find.text('Trip'), findsOneWidget);
      await t.enterText(field, 'next');
      await t.pump();
      expect(find.text('Trip'), findsNothing);
      await t.tap(find.text('Preview Group'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirm & Join Group'));
      await t.pumpAndSettle();
      expect(find.text('Please retry'), findsOneWidget);
      expect(refresh, 0);
      await t.tap(find.text('Confirm & Join Group'));
      await t.pumpAndSettle();
      expect(refresh, 1);
      expect(find.text('Members & Settings'), findsOneWidget);
    },
  );
}
