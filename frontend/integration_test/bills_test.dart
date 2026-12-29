import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kharcha/features/auth/repository.dart';
import 'package:kharcha/features/bills/view.dart';
import 'package:kharcha/features/groups/repository.dart';
import 'package:material_ui/material_ui.dart';

class Fixture implements GroupRepository {
  final rows = <Data>[];
  int attempts = 0;
  @override
  Future<List<Data>> bills(String id) async => rows;
  @override
  Future<Data> saveBill(String id, Data body) async {
    if (++attempts == 1) throw const Failure(503, 'Offline');
    final result = {
      ...body,
      'version': 1,
      'creatorId': 'a',
      'payerName': 'Anya',
      'participants': [
        for (final p in body['participants'])
          {
            ...p as Data,
            'name': names[p['id']],
            'amountPaise': p['id'] == 'a' ? 3334 : 3333,
          },
      ],
    };
    rows.add(result);
    return result;
  }

  @override
  Future<Data> deleteBill(String id, Data bill) async {
    rows.clear();
    return {};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const names = {'a': 'Anya', 'b': 'Bina', 'c': 'Chirag'};

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('bill preview, retry, details and delete with fixture members', (
    t,
  ) async {
    final group = Group({
      'groupId': 'trip',
      'groupName': 'Weekend trip',
      'admin': true,
      'members': [
        for (final m in names.entries)
          {
            'id': m.key,
            'fullName': m.value,
            'admin': m.key == 'a',
            'self': m.key == 'a',
          },
      ],
    });
    final repo = Fixture();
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
      final target = find.text(label);
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap('Add Bill');
    await t.enterText(find.byType(TextFormField).first, '100');
    await t.enterText(find.byType(TextFormField).at(1), 'Lunch');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await binding.takeScreenshot('phase4-form');
    await t.ensureVisible(find.text('Save Bill'));
    await t.pumpAndSettle();
    expect(find.text('₹33.34'), findsOneWidget);
    expect(find.text('₹33.33'), findsNWidgets(2));
    await binding.takeScreenshot('phase4-preview');
    await tap('Save Bill');
    expect(refreshes, 0);
    await tap('Save Bill');
    expect(refreshes, 1);
    await tap('Lunch');
    await binding.takeScreenshot('phase4-details');
    await tap('Delete Bill');
    await tap('Delete');
    expect(refreshes, 2);
    expect(find.text('No shared bills yet.'), findsOneWidget);
  });
}
