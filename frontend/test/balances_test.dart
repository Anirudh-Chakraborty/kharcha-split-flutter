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
