import '../../ledger_date.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../auth/repository.dart';
import '../auth/state.dart';
import '../dashboard/dashboard.dart';
import '../dashboard/controls.dart';
import '../../brand.dart';

const pushChannel = MethodChannel('kharcha/push');

class InboxRepository {
  final AuthState auth;
  InboxRepository(this.auth);
  Future<Data> load() => auth.repo.authenticatedGet('../inbox');
  Future<Data> post(String path, Data body) =>
      auth.repo.authenticated('../inbox/$path', body: body);
  Future<void> syncDevice({bool enable = false}) async {
    final owner = auth.repo.email;
    final registration = await pushChannel.invokeMapMethod<String, dynamic>(
      enable ? 'enable' : 'sync',
    );
    if (registration != null &&
        owner != null &&
        owner == auth.repo.email &&
        auth.screen == Screen.account) {
      await post('device', registration);
    }
  }
}

class InboxPanel extends StatefulWidget {
  final AuthState auth;
  final bool profile;
  final List<Balance> debts;
  const InboxPanel(
    this.auth, {
    super.key,
    this.profile = false,
    this.debts = const [],
  });
  @override
  State<InboxPanel> createState() => _InboxPanelState();
}

class _InboxPanelState extends State<InboxPanel> {
  late final repo = InboxRepository(widget.auth);
  late Future<Data> future = repo.load();
  String filter = 'All';
  bool busy = false;
  void reload() => setState(() {
    future = repo.load();
  });
  Future<void> write(String path, Data body, {String? name, bool? push}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (push == false) await pushChannel.invokeMethod<void>('clear');
      await repo.post(path, body);
      if (!mounted) return;
      if (name != null) widget.auth.rename(name);
      if (path.contains('/remind/')) message('Reminder sent in Kharcha.');
      reload();
      if (push == true) {
        try {
          await repo.syncDevice(enable: true);
        } catch (_) {
          if (mounted) {
            message(
              'Push setup failed. Check Android permissions and try again.',
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        message(
          e is Failure && e.status == 429
              ? 'Already reminded in the last 24 hours.'
              : e is Failure && e.status == 409
              ? 'No outstanding amount available.'
              : 'Could not save. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> edit(bool enabled) async {
    var name = widget.auth.name!;
    final value = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Edit name'),
        content: TextFormField(
          initialValue: name,
          maxLength: 100,
          autofocus: true,
          onChanged: (v) => name = v,
          decoration: const InputDecoration(labelText: 'Full name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (name.trim().isNotEmpty) Navigator.pop(c, name.trim());
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (mounted && value != null) {
      await write('profile', {
        'fullName': value,
        'pushEnabled': enabled,
      }, name: value);
    }
  }

  Widget section(String title) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(title, style: heading),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<Data>(
    future: future,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (!s.hasData) {
        return Notice('Could not load notifications.', retry: reload);
      }
      final enabled = s.data!['pushEnabled'] == true;
      if (widget.profile) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Panel(
              ListTile(
                title: Text(widget.auth.name!),
                subtitle: Text(widget.auth.repo.email ?? ''),
                leading: const Icon(Icons.person, color: pine),
                trailing: const Icon(Icons.edit),
                onTap: busy ? null : () => edit(enabled),
              ),
            ),
            section('Notifications'),
            Panel(
              SwitchListTile(
                title: const Text('Push notifications'),
                subtitle: const Text('In-app updates stay in Activity.'),
                value: enabled,
                onChanged: busy
                    ? null
                    : (v) => write('profile', {
                        'fullName': widget.auth.name!,
                        'pushEnabled': v,
                      }, push: v),
              ),
            ),
          ],
        );
      }
      final events = (s.data!['events'] as List)
          .cast<Data>()
          .where(
            (e) => switch (filter) {
              'Unread' => e['seen'] == false,
              'Bills' => e['kind'].startsWith('Bill') as bool,
              'Payments' => RegExp('^(Settlement|Payment)').hasMatch(e['kind']),
              'Groups' => RegExp('^(Member|Group)').hasMatch(e['kind']),
              _ => true,
            },
          )
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          section('Recent activity'),
          Wrap(
            spacing: 6,
            children: [
              for (final f in ['All', 'Unread', 'Bills', 'Payments', 'Groups'])
                ChoiceChip(
                  label: Text(f),
                  selected: f == filter,
                  onSelected: (_) => setState(() => filter = f),
                ),
              IconButton(
                tooltip: 'Refresh activity',
                onPressed: busy ? null : reload,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (events.isEmpty) const Notice('No activity here yet.'),
          for (final e in events)
            Panel(
              ListTile(
                title: Text(
                  "${e['kind']}${e['amountPaise'] == null ? '' : ' · ${rupees(e['amountPaise'])}'}",
                  style: TextStyle(
                    fontWeight: e['seen'] ? FontWeight.normal : FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  "${e['actor']} · ${e['groupName']}\n${ledgerDate(context, e['occurredAt'])}",
                ),
                trailing: IconButton(
                  tooltip: e['seen'] ? 'Mark unread' : 'Mark read',
                  icon: Icon(
                    e['seen'] ? Icons.drafts_outlined : Icons.mark_email_unread,
                    color: pine,
                  ),
                  onPressed: busy
                      ? null
                      : () => write("${e['id']}/read", {'seen': !e['seen']}),
                ),
              ),
            ),
          if (widget.debts.isNotEmpty) section('Payment reminders'),
          for (final d in widget.debts)
            Panel(
              ListTile(
                title: Text(d.person),
                subtitle: Text(d.group),
                trailing: TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (await confirmAction(
                                context,
                                'Remind ${d.person} in ${d.group}',
                              ) &&
                              mounted) {
                            await write(
                              '${d.groupId}/remind/${d.personId}',
                              {},
                            );
                          }
                        },
                  child: const Text('Remind'),
                ),
              ),
            ),
        ],
      );
    },
  );
}
