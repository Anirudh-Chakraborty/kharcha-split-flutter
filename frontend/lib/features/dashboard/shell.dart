import '../bills/view.dart';
import '../groups/view.dart';
import '../groups/repository.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../brand.dart';
import '../auth/state.dart';
import 'dashboard.dart';
import 'controls.dart';

enum TabPage {
  home('Home', Icons.home),
  groups('Groups', Icons.group),
  add('Add Bill', Icons.add_circle),
  activity('Activity', Icons.receipt_long),
  profile('Profile', Icons.person);

  final String label;
  final IconData icon;
  const TabPage(this.label, this.icon);
}

class DashboardShell extends StatefulWidget {
  final AuthState auth;
  const DashboardShell(this.auth, {super.key});
  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell> {
  @override
  void initState() {
    super.initState();
    invitations.setMethodCallHandler((call) async {
      if (call.method == 'open' && mounted) {
        openGroup(link: call.arguments as String);
      }
    });
    initialInvite();
  }

  Future<void> initialInvite() async {
    try {
      final link = await invitations.invokeMethod<String>('initial');
      if (mounted && link != null) openGroup(link: link);
    } on MissingPluginException {
      return;
    }
  }

  @override
  void dispose() {
    invitations.setMethodCallHandler(null);
    super.dispose();
  }

  void openGroup({String? id, bool join = false, String? link}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GroupView(
          GroupRepository(widget.auth),
          () {
            if (mounted) reload();
          },
          id: id,
          join: join || link != null,
          link: link,
        ),
      ),
    );
  }

  TabPage tab = TabPage.home;
  late Future<Dashboard> future = DashboardRepository(widget.auth).load();
  String query = '';
  String? selected;

  Future<void> addBill(String id) async {
    if (selected != null) return;
    setState(() => selected = id);
    final repo = GroupRepository(widget.auth);
    try {
      final group = await repo.details(id);
      if (!mounted || tab != TabPage.add || selected != id) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Bills(repo, group, () {
            if (mounted) reload();
          }, create: true),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load group. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => selected = null);
    }
  }

  void go(TabPage next) => setState(() => tab = next);
  void reload() => setState(() {
    future = DashboardRepository(widget.auth).load();
    selected = null;
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<Dashboard>(
    future: future,
    builder: (context, snapshot) {
      final loading = snapshot.connectionState != ConnectionState.done;
      final data = loading ? null : snapshot.data;
      final auth = widget.auth;
      return PopScope(
        canPop: tab == TabPage.home,
        onPopInvokedWithResult: (pop, _) {
          if (!pop) go(TabPage.home);
        },
        child: Scaffold(
          appBar: LedgerHeader(
            data?.net,
            auth.name!,
            () => go(TabPage.profile),
          ),
          bottomNavigationBar: NavigationBar(
            backgroundColor: Colors.white,
            indicatorColor: mint,
            selectedIndex: tab.index,
            onDestinationSelected: (i) => go(TabPage.values[i]),
            destinations: [
              for (final page in TabPage.values)
                NavigationDestination(
                  icon: Icon(
                    page.icon,
                    color: pine,
                    size: page == TabPage.add ? 32 : 24,
                  ),
                  label: page.label,
                ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: IndexedStack(
                  index: tab.index,
                  children: [
                    for (final page in TabPage.values)
                      if (page == TabPage.profile)
                        list(page, [
                          section('Profile'),
                          Panel(
                            ListTile(
                              leading: const Icon(Icons.person, color: pine),
                              title: Text(auth.name!),
                              subtitle: Text(auth.repo.email ?? ''),
                            ),
                          ),
                          section('Preferences'),
                          const Panel(
                            ListTile(
                              title: Text('Currency format'),
                              subtitle: Text('Indian Rupees (INR ₹)'),
                            ),
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            onPressed: auth.busy
                                ? null
                                : () async {
                                    if (await confirmAction(
                                          context,
                                          'Sign out',
                                        ) &&
                                        mounted) {
                                      await auth.submit();
                                    }
                                  },
                            icon: const Icon(Icons.logout),
                            label: const Text('Sign out'),
                          ),
                          if (auth.message != null) Text(auth.message!),
                        ])
                      else if (loading)
                        const Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Loading dashboard',
                          ),
                        )
                      else if (data == null)
                        Center(
                          child: Notice(
                            'Could not load balances. Check your connection.',
                            retry: reload,
                          ),
                        )
                      else
                        list(page, content(page, data)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget list(TabPage page, List<Widget> children) => ListView(
    primary: false,
    key: PageStorageKey(page),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
    children: children,
  );
  Widget section(String name) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 6),
    child: Text(name, style: heading),
  );

  List<Widget> rows(List<Balance> items, String empty) => [
    if (items.isEmpty) Notice(empty),
    for (final item in items)
      Panel(
        ListTile(
          title: Text(
            item.person,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.group),
              Text(
                '${switch (item.incoming) {
                  true => "Confirm receipt",
                  false => "Awaiting confirmation",
                  null => item.amount > 0 ? "Owes you" : "You owe",
                }} · ${rupees(item.amount.abs())}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: item.amount < 0 ? clay : pine,
                ),
              ),
            ],
          ),
        ),
      ),
  ];

  void balances(Dashboard data, bool pay) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            section(pay ? 'Settle Up' : 'Balances'),
            if (pay)
              const Text(
                'Payments are not available yet. Pending amounts remain outstanding.',
              ),
            ...rows(
              data.debts.where((b) => !pay || b.amount < 0).toList(),
              'No outstanding debts.',
            ),
          ],
        ),
      ),
    );
  }

  void deferred(String action) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('$action is not available yet.')));

  List<Widget> content(TabPage page, Dashboard data) {
    final incoming = data.pending.where((p) => p.incoming!).toList();
    final groups = data.groups.entries
        .where(
          (g) =>
              page != TabPage.add ||
              g.value.toLowerCase().contains(query.trim().toLowerCase()),
        )
        .toList();
    final groupCards = <Widget>[
      if (groups.isEmpty)
        Notice(
          data.groups.isEmpty
              ? 'Create or join a group before adding a bill.'
              : 'No matching groups.',
        ),
      for (final group in groups)
        Panel(
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: mint,
              child: Icon(Icons.group, color: pine),
            ),
            title: Text(group.value),
            subtitle: Text(
              'Net ${rupees(data.debts.where((d) => d.groupId == group.key).fold<int>(0, (n, d) => n + d.amount))}',
            ),
            trailing: page == TabPage.add
                ? Icon(
                    selected == group.key
                        ? Icons.check_circle
                        : Icons.chevron_right,
                    color: pine,
                  )
                : null,
            onTap: page == TabPage.add
                ? () => addBill(group.key)
                : () => openGroup(id: group.key),
          ),
        ),
    ];
    return switch (page) {
      TabPage.home => [
        Row(
          children: [
            Metric('You owe', rupees(data.owe), color: clay),
            const SizedBox(width: 10),
            Metric('You are owed', rupees(data.owed)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Shortcut(
                'Add Bill',
                Icons.add_circle,
                () => go(TabPage.add),
              ),
            ),
            Expanded(
              child: Shortcut(
                'Settle Up',
                Icons.handshake,
                () => balances(data, true),
              ),
            ),
            Expanded(
              child: Shortcut('New Group', Icons.group_add, () => openGroup()),
            ),
            Expanded(
              child: Shortcut(
                'Balances',
                Icons.calculate,
                () => balances(data, false),
              ),
            ),
          ],
        ),
        Row(
          children: [
            const Expanded(child: Text('Outstanding Debts', style: heading)),
            IconButton(
              tooltip: 'Refresh balances',
              onPressed: reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        ...rows(data.debts, 'No outstanding debts.'),
        section('Pending confirmations'),
        ...rows(data.pending, 'No pending payments.'),
        if (incoming.isNotEmpty)
          const Text('Check your bank account before confirming receipt.'),
        section('Your Groups'),
        ...groupCards,
      ],
      TabPage.groups => [
        Row(
          children: [
            Metric('Active Groups', '${data.groups.length}'),
            const SizedBox(width: 10),
            Metric('Pending Confirms', '${incoming.length}'),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Shortcut(
                'Create Group',
                Icons.group_add,
                () => openGroup(),
              ),
            ),
            Expanded(
              child: Shortcut(
                'Join via Code',
                Icons.qr_code_scanner,
                () => openGroup(join: true),
              ),
            ),
          ],
        ),
        section('Your Groups'),
        ...groupCards,
      ],
      TabPage.add => [
        section('Select Group'),
        const Text('Choose where to add this bill'),
        const SizedBox(height: 16),
        SearchInput(
          label: 'Search groups',
          initialValue: query,
          onChanged: (value) => setState(() {
            query = value;
            selected = null;
          }),
        ),
        section('Active Groups'),
        ...groupCards,
        if (selected != null) const LinearProgressIndicator(),
        TextButton(
          onPressed: () => openGroup(),
          child: const Text('Create New Group'),
        ),
      ],
      TabPage.activity => [
        Row(
          children: [
            Metric('Needs your confirmation', '${incoming.length}'),
            const SizedBox(width: 10),
            Metric(
              'Awaiting others',
              '${data.pending.length - incoming.length}',
            ),
          ],
        ),
        section('Pending Confirmations'),
        ...rows(data.pending, 'No pending payments.'),
      ],
      TabPage.profile => [],
    };
  }
}
