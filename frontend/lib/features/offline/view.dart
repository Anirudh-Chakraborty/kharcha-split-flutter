import '../../ledger_date.dart';

import 'package:material_ui/material_ui.dart';

import '../dashboard/dashboard.dart';
import 'outbox.dart';

class QueuePage extends StatelessWidget {
  final Outbox box;
  final VoidCallback refresh;
  const QueuePage(this.box, this.refresh, {super.key});
  Future<void> retry(String id) async {
    if (await box.sync(retry: id)) refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Offline Bill Queue')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: box,
        builder: (context, _) {
          final count = box.items.values
              .where((r) => r['state'] != 'Synchronized')
              .length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '$count waiting to sync',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const ListTile(
                tileColor: Color(0xffe8f3ec),
                leading: Icon(Icons.cloud_sync),
                title: Text(
                  'Bills stay on this device until synced. Only confirmed bills affect balances.',
                ),
              ),
              if (box.error != null) Text(box.error!),
              if (box.items.isEmpty) const Text('No saved bills'),
              for (final state in [
                'Failed',
                'Syncing',
                'Pending',
                'Synchronized',
              ])
                for (final MapEntry(key: id, value: r) in box.items.entries)
                  if ((box.sending.contains(id) ? 'Syncing' : r['state']) ==
                      state)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            Text(
                              r['body']['description'],
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              "${r['name']} · ${ledgerDate(context, r['body']['date'])}",
                            ),
                            Text(rupees(r['body']['amountPaise'])),
                            if (r['error'] != null) Text(r['error']),
                            if (state == 'Pending' || state == 'Failed')
                              Wrap(
                                children: [
                                  TextButton(
                                    onPressed: () async {
                                      if (await showDialog<bool>(
                                            context: context,
                                            builder: (c) => AlertDialog(
                                              title: const Text(
                                                'Discard local bill?',
                                              ),
                                              content: const Text(
                                                'This stops retries. A bill already received by the server will remain in history.',
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(c, false),
                                                  child: const Text('Cancel'),
                                                ),
                                                FilledButton(
                                                  onPressed: () =>
                                                      Navigator.pop(c, true),
                                                  child: const Text('Discard'),
                                                ),
                                              ],
                                            ),
                                          ) ==
                                          true) {
                                        await box.discard(id);
                                      }
                                    },
                                    child: const Text('Discard'),
                                  ),
                                  OutlinedButton(
                                    onPressed: box.running
                                        ? null
                                        : () => retry(id),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
              FilledButton.icon(
                onPressed: box.running ? null : () => retry('all'),
                icon: const Icon(Icons.sync),
                label: Text('Retry All ($count)'),
              ),
            ],
          );
        },
      ),
    ),
  );
}
