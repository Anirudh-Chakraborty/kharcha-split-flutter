import '../dashboard/payments.dart';
import '../dashboard/balances.dart';
import '../dashboard/dashboard.dart';
import '../bills/view.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../brand.dart';
import '../dashboard/controls.dart';
import 'repository.dart';
import 'state.dart';

const invitations = MethodChannel('kharcha/invitations');

class GroupView extends StatefulWidget {
  final GroupRepository repo;
  final VoidCallback refresh;
  final String? id, link;
  final bool join;
  const GroupView(
    this.repo,
    this.refresh, {
    this.id,
    this.link,
    this.join = false,
    super.key,
  });
  @override
  State<GroupView> createState() => _GroupViewState();
}

class _GroupViewState extends State<GroupView> {
  late final state = GroupState(widget.repo, widget.refresh);
  final name = TextEditingController();
  late final code = TextEditingController(text: widget.link);
  bool settings = false;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.id != null) state.load(widget.id!);
    if (widget.link != null) state.inspect(widget.link!);
    widget.repo.auth.addListener(checkSession);
  }

  void checkSession() {
    if (widget.repo.auth.name == null && mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  void dispose() {
    widget.repo.auth.removeListener(checkSession);
    state.dispose();
    scroll.dispose();
    name.dispose();
    code.dispose();
    super.dispose();
  }

  void toast(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<bool> dialog(
    String title,
    String message,
    String action, {
    bool cancel = true,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(message),
          actions: [
            if (cancel)
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: SizedBox(
                width: cancel ? null : 240,
                child: Text(action, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> enter(bool create) async {
    FocusScope.of(context).unfocus();
    if (create && name.text.trim().isEmpty) {
      toast('Enter a group name.');
      return;
    }
    if (!await state.enter(create ? name.text.trim() : null) || !mounted) {
      return;
    }
    scroll.jumpTo(0);
    final g = state.group!;
    if (create) {
      await dialog(
        '${g.name} created',
        'Share joining code ${g.code} to invite members to your new group.',
        'Done',
        cancel: false,
      );
    } else {
      toast('Joined ${g.name}');
    }
  }

  Future<void> change(bool regenerate) async {
    final action = regenerate ? 'Regenerate' : 'Revoke';
    if (await dialog(
          '$action invitation?',
          'The old code and link will stop working.',
          action,
        ) &&
        mounted) {
      if (await state.rotate(regenerate)) {
        toast(regenerate ? 'New invitation ready' : 'Invitation revoked');
      }
    }
  }

  Future<void> leave() async {
    if (await dialog(
          'Leave group?',
          'You will lose access to ${state.group!.name}. You’ll need an invitation to rejoin.',
          'Leave Group',
        ) &&
        mounted) {
      if (await state.leave() && mounted) {
        toast('Left group');
        Navigator.pop(context);
      }
    }
  }

  Widget card(List<Widget> children) => Panel(
    Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: children,
      ),
    ),
  );
  Widget button(String label, VoidCallback action) => FilledButton(
    onPressed: state.busy ? null : action,
    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
    child: Text(label),
  );

  List<Widget> forms() {
    final create = card([
      const Text('Create a group', style: heading),
      const Text('Name your group and share the joining code with friends.'),
      TextField(
        controller: name,
        enabled: !state.busy,
        maxLength: 100,
        decoration: const InputDecoration(labelText: 'Group name'),
      ),
      button('Create Group', () => enter(true)),
    ]);
    final join = card([
      const Text('Join a group', style: heading),
      const Text('Enter the invitation code or link shared by a group member.'),
      TextField(
        controller: code,
        enabled: !state.busy,
        autocorrect: false,
        enableSuggestions: false,
        decoration: const InputDecoration(labelText: 'Joining code or link'),
        onChanged: (_) => state.resetPreview(),
      ),
      if (state.preview case final p?) ...[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Group preview'),
              Text(p.name, style: heading),
              Text('Created by ${p.creator}'),
              Text('${p.count} members'),
            ],
          ),
        ),
        button('Confirm & Join Group', () => enter(false)),
      ] else
        button('Preview Group', () {
          FocusScope.of(context).unfocus();
          state.inspect(code.text);
        }),
    ]);
    return [
      widget.join ? join : create,
      const Center(child: Text('OR')),
      widget.join ? create : join,
    ];
  }

  Future<void> copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    toast('Copied');
  }

  List<Widget> details(Group g) {
    final count = g.members.length;
    return [
      card([
        const Text('Group Details', style: heading),
        Text(g.name, style: heading),
        Text('$count ${count == 1 ? "member" : "members"}'),
        if (!settings)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.group, color: pine),
            title: const Text('Members & Settings'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => settings = true),
          ),
      ]),
      card([
        const Text('Invite Code', style: heading),
        if (g.code != null) ...[
          SelectableText(g.code!, style: heading),
          Wrap(
            children: [
              TextButton.icon(
                onPressed: () => copy(g.code!),
                icon: const Icon(Icons.content_copy),
                label: const Text('Copy code'),
              ),
              TextButton(
                onPressed: () => copy(g.link!),
                child: const Text('Copy link'),
              ),
              TextButton.icon(
                onPressed: () async {
                  try {
                    await invitations.invokeMethod<void>(
                      'share',
                      'Join ${g.name} on Kharcha\n${g.link}\nCode: ${g.code}',
                    );
                  } on PlatformException {
                    toast('Could not share. Copy the link instead.');
                  }
                },
                icon: const Icon(Icons.share),
                label: const Text('Share'),
              ),
            ],
          ),
        ] else
          const Text('Invitation revoked'),
        if (settings && g.admin)
          Wrap(
            children: [
              if (g.code != null)
                TextButton(
                  onPressed: () => change(false),
                  child: const Text('Revoke'),
                ),
              TextButton(
                onPressed: () => change(true),
                child: const Text('Regenerate'),
              ),
            ],
          ),
      ]),
      if (settings) ...[
        card([
          Text('Members ($count)', style: heading),
          for (final m in g.members)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: mint,
                child: Icon(Icons.person, color: pine),
              ),
              title: Text('${m.name}${m.self ? " (You)" : ""}'),
              subtitle: Text(m.admin ? 'Admin' : 'Member'),
            ),
        ]),
        if (!g.admin)
          OutlinedButton.icon(
            onPressed: leave,
            icon: const Icon(Icons.logout),
            label: const Text('Leave Group'),
          ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final g = state.group;
      return PopScope(
        canPop: !settings && !state.busy,
        onPopInvokedWithResult: (pop, _) {
          if (!pop && !state.busy) setState(() => settings = false);
        },
        child: DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: pine,
              foregroundColor: Colors.white,
              title: Text(
                settings
                    ? 'Group Settings'
                    : g?.name ??
                          (widget.id == null
                              ? 'Create or Join Group'
                              : 'Group Details'),
              ),
              bottom: g != null && !settings
                  ? const TabBar(
                      isScrollable: true,
                      labelColor: Colors.white,
                      unselectedLabelColor: Colors.white70,
                      tabs: [
                        Tab(text: 'Details'),
                        Tab(text: 'Expenses'),
                        Tab(text: 'Balances'),
                        Tab(text: 'Settle'),
                      ],
                    )
                  : null,
              actions: [
                if (g != null && !settings)
                  IconButton(
                    tooltip: 'Group Balances',
                    icon: const Icon(Icons.balance),
                    onPressed: state.busy
                        ? null
                        : () => showBalances(
                            context,
                            DashboardRepository(widget.repo.auth),
                            group: g.id,
                          ),
                  ),
                if (g != null && !settings)
                  IconButton(
                    tooltip: 'Group Expenses',
                    icon: const Icon(Icons.receipt_long),
                    onPressed: state.busy
                        ? null
                        : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => Bills(widget.repo, g, () {
                                widget.refresh();
                                if (mounted) state.load(g.id);
                              }),
                            ),
                          ),
                  ),
                if (g != null)
                  IconButton(
                    tooltip: 'Refresh group',
                    onPressed: state.busy ? null : () => state.load(g.id),
                    icon: const Icon(Icons.refresh),
                  ),
              ],
            ),
            body: Builder(
              builder: (_) {
                final detailsView = SafeArea(
                  child: Column(
                    children: [
                      if (state.busy) const LinearProgressIndicator(),
                      if (state.error != null)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              state.error!,
                              style: const TextStyle(color: clay),
                            ),
                          ),
                        ),
                      Expanded(
                        child: AbsorbPointer(
                          absorbing: state.busy,
                          child: ListView(
                            controller: scroll,
                            padding: const EdgeInsets.all(16),
                            children: [
                              if (g != null)
                                ...details(g)
                              else if (widget.id == null)
                                ...forms()
                              else if (!state.busy)
                                button('Retry', () => state.load(widget.id!)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
                if (g == null || settings) return detailsView;
                final repo = DashboardRepository(widget.repo.auth);
                return TabBarView(
                  children: [
                    detailsView,
                    Bills(widget.repo, g, () {
                      widget.refresh();
                      ledgerChanges.value++;
                    }, embedded: true),
                    balanceView(repo, g.id, embedded: true),
                    settlements(repo, g.id),
                  ],
                );
              },
            ),
          ),
        ),
      );
    },
  );
}
