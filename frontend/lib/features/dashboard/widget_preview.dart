import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../brand.dart';
import 'controls.dart';
import 'dashboard.dart';

class WidgetPreview extends StatelessWidget {
  final Dashboard? snapshot;
  final MethodChannel channel;
  const WidgetPreview(this.snapshot, this.channel, {super.key});

  Future<void> pin(BuildContext context) async {
    try {
      if (await channel.invokeMethod<bool>('pin') == true) return;
    } on PlatformException {
      // Launcher may not support pinning.
    } on MissingPluginException {
      // The native host is unavailable.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Use the launcher widget picker to add Kharcha.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = snapshot;
    return Scaffold(
      appBar: AppBar(title: const Text('Widgets')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Android Home Screen'),
            const SizedBox(height: 20),
            const Text('Your balances at a glance', style: heading),
            const SizedBox(height: 8),
            const Text(
              'See what you owe and what friends owe you right from your home screen.',
            ),
            const SizedBox(height: 24),
            const Text('Home Screen Preview', style: heading),
            Panel(
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Row(
                      children: [
                        logo(36),
                        const SizedBox(width: 10),
                        const Expanded(child: Text('Kharcha', style: heading)),
                      ],
                    ),
                    if (data == null)
                      const Text('Open Kharcha online to refresh balances.')
                    else ...[
                      Text('Net ${rupees(data.net)}', style: heading),
                      Row(
                        children: [
                          Metric('You are owed', rupees(data.owed)),
                          const SizedBox(width: 8),
                          Metric('You owe', rupees(data.owe), color: clay),
                        ],
                      ),
                      const Text('Cached balance snapshot'),
                    ],
                  ],
                ),
              ),
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.visibility_outlined),
              title: Text('Home screen visibility'),
              subtitle: Text(
                'Anyone who sees your home screen can see cached balances.',
              ),
            ),
            FilledButton.icon(
              onPressed: () => pin(context),
              icon: const Icon(Icons.add),
              label: const Text('Add widget'),
            ),
          ],
        ),
      ),
    );
  }
}
