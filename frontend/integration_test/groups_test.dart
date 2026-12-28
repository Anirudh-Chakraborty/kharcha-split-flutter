import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/auth/state.dart';
import 'package:kharcha/features/groups/repository.dart';
import 'package:kharcha/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('create, rotate, preview, join and leave on two accounts', (
    t,
  ) async {
    const password = String.fromEnvironment('GROUP_TEST_PASSWORD');
    expect(password, isNotEmpty);
    final repo = AuthRepository(
      Api(http.Client()),
      const FlutterSecureStorage(),
    );
    final auth = AuthState(repo);
    final groups = GroupRepository(auth);
    Future<void> login(String email) async {
      await repo.authenticate('login', {'email': email, 'password': password});
      await t.pumpWidget(Kharcha(auth, key: UniqueKey()));
      await t.pump(const Duration(seconds: 1));
    }

    Future<void> waitFor(String label) async {
      for (int i = 0; i < 100 && find.text(label).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(label), findsWidgets, reason: label);
      await t.pumpAndSettle();
    }

    Future<void> tap(String label) async {
      await waitFor(label);
      final target = find.text(label).last;
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Future<void> shot(String name) async {
      await t.pumpAndSettle();
      await binding.takeScreenshot(name);
    }

    await login(const String.fromEnvironment('GROUP_ADMIN'));
    await tap('Groups');
    await binding.convertFlutterSurfaceToImage();
    await t.pumpAndSettle();
    await shot('overview');
    await tap('Create Group');
    await t.enterText(find.byType(TextField).first, 'Coorg Weekend');
    await tap('Create Group');
    await waitFor('Done');
    await shot('created');
    await tap('Done');
    await tap('Members & Settings');
    await tap('Copy code');
    await tap('Revoke');
    await tap('Revoke');
    await waitFor('Invitation revoked');
    await tap('Regenerate');
    await tap('Regenerate');
    await waitFor('Copy code');
    final list = await repo.authenticatedGet('../groups');
    final group = await groups.details(list['groups'].first['groupId']);
    expect(group.admin, isTrue);
    await t.pumpWidget(const SizedBox());
    await repo.logout();
    auth.screen = Screen.splash;
    await login(const String.fromEnvironment('GROUP_MEMBER'));
    await tap('Groups');
    await tap('Join via Code');
    await t.enterText(find.byType(TextField).first, group.link!);
    await tap('Preview Group');
    await waitFor('Confirm & Join Group');
    await shot('preview');
    await tap('Confirm & Join Group');
    await waitFor('Members & Settings');
    await shot('details');
    await tap('Members & Settings');
    await waitFor('Members (2)');
    expect(find.text('Revoke'), findsNothing);
    await shot('members');
    await tap('Leave Group');
    await shot('leave');
    await tap('Leave Group');
    await waitFor('Create or join a group before adding a bill.');
    await shot('left');
    await repo.logout();
  });
}
