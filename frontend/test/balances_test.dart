import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kharcha/features/dashboard/balances.dart';
import 'package:kharcha/features/dashboard/dashboard.dart';
import 'package:material_ui/material_ui.dart';

class Fixture implements DashboardRepository {
  final first = Completer<Dashboard>();
  int calls = 0;
  @override
  Future<Dashboard> balances(String? group) async {
    if (++calls == 1) return first.future;
    return Dashboard({
      'groups': [],
      'debts': [],
      'pending': [],
      'owePaise': 0,
      'owedPaise': 0,
      'netPaise': 0,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('direction filters leave group and pending balances intact', (
    t,
  ) async {
    final repo = Fixture();
    repo.first.complete(
      Dashboard({
        'groups': [
          {'groupId': 'g', 'groupName': 'Trip'},
        ],
        'debts': [
          for (final (name, amount) in [('Sam', 101), ('Lee', -200)])
            {
              'groupId': 'g',
              'personId': name,
              'personName': name,
              'amountPaise': amount,
            },
        ],
        'pending': [
          {
            'groupId': 'g',
            'personId': 'Sam',
            'personName': 'Sam',
            'incoming': true,
            'amountPaise': 10,
            'id': 'p',
          },
        ],
        'owePaise': 200,
        'owedPaise': 101,
        'netPaise': -99,
      }),
    );
    await t.pumpWidget(MaterialApp(home: balanceView(repo, null)));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ChoiceChip, 'Owed to you'));
    await t.pumpAndSettle();
    expect(find.text('Lee'), findsNothing);
    expect(find.text('Sam'), findsNWidgets(2));
    await t.tap(find.widgetWithText(ChoiceChip, 'You owe'));
    await t.pumpAndSettle();
    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('Lee'), findsOneWidget);
    expect(repo.calls, 1);
  });

  testWidgets('narrow balances loading, safe error, retry and empty', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final repo = Fixture();
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBalances(context, repo),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.first.completeError(Exception('private'));
    await t.pumpAndSettle();
    expect(find.textContaining('private'), findsNothing);
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    expect(find.text('No outstanding debts.'), findsOneWidget);
  });
}
