import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/auth/state.dart';
import 'package:kharcha/features/bills/view.dart';
import 'package:kharcha/features/groups/repository.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('three verified members and real group balances', (t) async {
    const id = String.fromEnvironment('TEST_GROUP');
    expect(id, isNotEmpty);
    FlutterSecureStorage.setMockInitialValues({});
    final client = http.Client();
    final api = AuthRepository(Api(client), const FlutterSecureStorage());
    await api.authenticate('login', {
      'email': const String.fromEnvironment('ACCOUNT0'),
      'password': const String.fromEnvironment('GROUP_TEST_PASSWORD'),
    });
    addTearDown(() async {
      await api.logout();
      client.close();
    });
    final repo = GroupRepository(AuthState(api));
    final group = await repo.details(id);
    expect(group.members.length, 3);
    int refreshes = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Bills(repo, group, () {
          refreshes++;
        }),
      ),
    );
    await t.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      final target = find.text(label).first;
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Future<int> owed() async =>
        (await api.authenticatedGet('../dashboard'))['owedPaise'];
    final initial = await owed();
    await tap('Add Bill');
    await t.enterText(find.byType(TextFormField).first, '100');
    await t.enterText(find.byType(TextFormField).at(1), 'Trip lunch');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await binding.takeScreenshot('phase4-live-form');
    await t.ensureVisible(find.text('Save Bill'));
    await t.pumpAndSettle();
    expect(find.text('₹33.34'), findsOneWidget);
    expect(find.text('₹33.33'), findsNWidgets(2));
    await binding.takeScreenshot('phase4-live-preview');
    await tap('Save Bill');
    expect(refreshes, 1);
    expect(await owed() - initial, anyOf(6666, 6667));
    await binding.takeScreenshot('phase4-live-history');
    await tap('Trip lunch');
    await binding.takeScreenshot('phase4-live-details');
    await tap('Edit Bill');
    await t.enterText(find.byType(TextFormField).first, '120');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await tap('Save Bill');
    expect(refreshes, 2);
    expect(await owed() - initial, 8000);
    await tap('Trip lunch');
    await tap('Delete Bill');
    await binding.takeScreenshot('phase4-live-delete');
    await tap('Delete');
    expect(refreshes, 3);
    expect(await owed(), initial);
    expect(find.text('No shared bills yet.'), findsOneWidget);
  });
}
