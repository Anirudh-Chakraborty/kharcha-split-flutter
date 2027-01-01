import '../../ledger_date.dart';
import 'payments.dart';

import 'package:material_ui/material_ui.dart';

import '../../brand.dart';
import 'controls.dart';
import 'dashboard.dart';

void showBalances(
  BuildContext context,
  DashboardRepository repo, {
  String? group,
}) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => balanceView(repo, group)),
  );
}

Widget balanceView(
  DashboardRepository repo,
  String? group, {
  bool embedded = false,
}) => BalancePage<Dashboard>(
  embedded: embedded,
  title: group == null ? 'Consolidated Balances' : 'Group Balances',
  load: () => repo.balances(group),
  content: (data) => [
    if (group != null) Text(data.groups[group]!, style: heading),
    SummaryBand(
      children: [
        Metric('You owe', rupees(data.owe), color: clay),
        const SizedBox(width: 12),
        Metric('You are owed', rupees(data.owed)),
      ],
    ),
    const SizedBox(height: 16),
    _Debts(repo, data.debts),
    if (data.pending.isNotEmpty) ...[
      const SizedBox(height: 16),
      const Text('Pending Confirmations', style: heading),
      const Text('These payments are still included in outstanding debt.'),
      for (final item in data.pending) BalanceTile(repo, item),
    ],
  ],
);

class _Debts extends StatefulWidget {
  final DashboardRepository repo;
  final List<Balance> debts;
  const _Debts(this.repo, this.debts);
  @override
  State<_Debts> createState() => _DebtsState();
}

class _DebtsState extends State<_Debts> {
  int directionFilter = 0;
  @override
  Widget build(BuildContext context) {
    final rows = widget.debts.where(
      (debt) => directionFilter == 0 || debt.amount.sign == directionFilter,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.debts.isNotEmpty)
          Wrap(
            spacing: 8,
            children: [
              for (final (sign, label) in [
                (0, 'All'),
                (-1, 'You owe'),
                (1, 'Owed to you'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: directionFilter == sign,
                  onSelected: (_) => setState(() => directionFilter = sign),
                ),
            ],
          ),
        const Text('Outstanding Debts', style: heading),
        if (rows.isEmpty) const Notice('No outstanding debts.'),
        for (final item in rows) BalanceTile(widget.repo, item),
      ],
    );
  }
}

String direction(int value) => value > 0
    ? 'Owes you'
    : value < 0
    ? 'You owe'
    : 'Settled';

class BalanceTile extends StatelessWidget {
  final DashboardRepository repo;
  final Balance item;
  const BalanceTile(this.repo, this.item, {super.key});

  @override
  Widget build(BuildContext context) {
    final label = switch (item.incoming) {
      true => 'Confirm receipt',
      false => 'Awaiting confirmation',
      null => direction(item.amount),
    };
    return Panel(
      ListTile(
        onTap: item.incoming != null
            ? () => reviewPayment(context, repo, item)
            : () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BalancePage<Breakdown>(
                    title: 'Individual Balance Details',
                    load: () => repo.details(item),
                    content: (data) => [
                      Text(data.person, style: heading),
                      Text(item.group),
                      const SizedBox(height: 12),
                      Panel(
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            '${direction(data.amount)} · ${rupees(data.amount.abs())}',
                            style: heading.copyWith(
                              fontSize: 24,
                              color: data.amount < 0 ? clay : pine,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (data.amount < 0)
                        Builder(
                          builder: (c) => FilledButton(
                            onPressed: () => pay(c, repo, item),
                            child: const Text('Settle Up'),
                          ),
                        ),
                      const Text('Balance breakdown', style: heading),
                      const Text(
                        'Positive amounts increase what you receive. Negative amounts increase what you owe.',
                      ),
                      if (data.entries.isEmpty)
                        const Notice('No contributing bills or repayments.'),
                      for (final entry in data.entries)
                        Panel(
                          ListTile(
                            leading: Icon(
                              entry.repayment
                                  ? Icons.check_circle_outline
                                  : Icons.receipt_long,
                              color: pine,
                            ),
                            title: Text(entry.description),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(ledgerDate(context, entry.date)),
                                Text(
                                  '${entry.delta > 0 ? "+" : ""}${rupees(entry.delta)}',
                                  style: heading.copyWith(
                                    color: entry.delta < 0 ? clay : pine,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        trailing: item.incoming == null
            ? const Icon(Icons.chevron_right)
            : null,
        title: Text(
          item.person,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.group),
            Text(
              '$label · ${rupees(item.amount.abs())}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: item.amount < 0 ? clay : pine,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BalancePage<T extends Object> extends StatefulWidget {
  final bool embedded;
  final String title;
  final Future<T> Function() load;
  final List<Widget> Function(T) content;
  const BalancePage({
    this.embedded = false,
    required this.title,
    required this.load,
    required this.content,
    super.key,
  });
  @override
  State<BalancePage<T>> createState() => _BalancePageState<T>();
}

class _BalancePageState<T extends Object> extends State<BalancePage<T>> {
  @override
  void initState() {
    super.initState();
    ledgerChanges.addListener(reload);
  }

  @override
  void dispose() {
    ledgerChanges.removeListener(reload);
    super.dispose();
  }

  late Future<T> result = widget.load();
  void reload() => setState(() {
    result = widget.load();
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.embedded
        ? null
        : AppBar(
            backgroundColor: pine,
            foregroundColor: Colors.white,
            title: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.title)),
            actions: [
              IconButton(
                tooltip: 'Refresh balances',
                onPressed: reload,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
    body: SafeArea(
      child: FutureBuilder<T>(
        future: result,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Notice(
                'Could not load balances. Check your connection and group access.',
                retry: reload,
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: widget.content(snapshot.requireData),
          );
        },
      ),
    ),
  );
}
