import '../../ledger_date.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import 'controls.dart';
import 'balances.dart';
import 'dashboard.dart';
import '../auth/repository.dart';

final ledgerChanges = ValueNotifier(0);

String decimal(int n) => '${n ~/ 100}.${(n % 100).toString().padLeft(2, '0')}';
int? parsePayment(String value) {
  if (!RegExp(r'^[0-9]{1,17}(\.[0-9]{1,2})?$').hasMatch(value)) return null;
  final parts = value.split('.');
  return int.tryParse(
    parts.first + (parts.length == 1 ? '00' : parts.last.padRight(2, '0')),
  );
}

class Payments {
  final DashboardRepository repo;
  Payments(this.repo);
  Future<Data> call(String path, [Data? body]) =>
      repo.auth.repo.authenticated('../groups/$path', body: body);
  Future<(Dashboard, List)> overview(String? group) async {
    final data = await repo.balances(group);
    final rows = (await call('settlements'))['payments'] as List;
    return (
      data,
      rows
          .where(
            (r) =>
                r['status'] != 'PENDING' &&
                (group == null || r['groupId'] == group),
          )
          .toList(),
    );
  }

  Future<int> available(Balance b) async {
    final data = await repo.balances(b.groupId);
    final debt = data.debts.where((x) => x.personId == b.personId).firstOrNull;
    return -(debt?.amount ?? 0) -
        data.pending
            .where((x) => x.personId == b.personId && x.incoming == false)
            .fold<int>(0, (s, x) => s + x.amount);
  }
}

Widget settlements(
  DashboardRepository repo, [
  String? group,
]) => BalancePage<(Dashboard, List)>(
  embedded: group != null,
  title: 'Settlements',
  load: () => Payments(repo).overview(group),
  content: (result) {
    final (data, history) = result;
    final due = data.debts.where((b) => b.amount < 0);
    return [
      const Text('Pairwise payments & history'),
      const SizedBox(height: 20),
      const Text('Recommended', style: heading),
      if (due.isEmpty && data.pending.isEmpty) const Text('No open payments'),
      for (final b in due)
        Card(
          child: Builder(
            builder: (c) => ListTile(
              title: Text('You → ${b.person}'),
              subtitle: Text('${b.group} · You owe ${rupees(-b.amount)}'),
              trailing: FilledButton(
                onPressed: () => pay(c, repo, b),
                child: const Text('Settle'),
              ),
            ),
          ),
        ),
      for (final b in data.pending) BalanceTile(repo, b),
      const SizedBox(height: 20),
      const Text('Settlement History', style: heading),
      if (history.isEmpty) const Text('No past payments'),
      for (final r in history)
        Card(
          child: ListTile(
            title: Text(
              r['incoming'] ? '${r["person"]} → You' : 'You → ${r["person"]}',
            ),
            subtitle: Builder(
              builder: (context) => Text(
                [
                  r['groupName'],
                  rupees(r['amountPaise']),
                  r['status'],
                  'Sent ${ledgerDate(context, r["createdAt"])}',
                  if (r['resolvedAt'] != null)
                    'Updated ${ledgerDate(context, r["resolvedAt"])}',
                  r['reason'],
                ].whereType<String>().join(' · '),
              ),
            ),
          ),
        ),
    ];
  },
);

Future<T?> prompt<T>(
  BuildContext c,
  String title,
  Widget content,
  List<Widget> Function(BuildContext) actions,
) => showDialog<T>(
  context: c,
  builder: (d) => AlertDialog(
    scrollable: true,
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    title: Text(title),
    content: SizedBox(width: 300, child: content),
    actions: actions(d),
  ),
);
Widget choice(BuildContext d, String label, [Object? value]) => switch (label) {
  'Done' || 'Mark as paid' || 'Open UPI app' || 'Confirm receipt' =>
    FilledButton(onPressed: () => Navigator.pop(d, value), child: Text(label)),
  _ => TextButton(onPressed: () => Navigator.pop(d, value), child: Text(label)),
};

bool _paymentBusy = false;
Future<void> guarded(BuildContext c, Future<void> Function() work) async {
  if (_paymentBusy) return;
  _paymentBusy = true;
  try {
    await work();
  } catch (_) {
    if (c.mounted) {
      ScaffoldMessenger.of(c).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not complete request. Check the details and refresh before retrying.',
          ),
        ),
      );
    }
  } finally {
    _paymentBusy = false;
  }
}

Future<void> editUpi(BuildContext c, DashboardRepository repo) =>
    guarded(c, () async {
      final api = Payments(repo);
      String id = (await api.call('receiving-upi'))['upiId'];
      if (!c.mounted) return;
      final save = await prompt<bool>(
        c,
        'Receiving UPI ID',
        TextFormField(
          initialValue: id,
          decoration: const InputDecoration(hintText: 'name@bank'),
          onChanged: (v) => id = v.trim(),
        ),
        (d) => [choice(d, 'Cancel'), choice(d, 'Save', true)],
      );
      if (save == true) {
        await api.call('receiving-upi', {'upiId': id});
        if (c.mounted) {
          ScaffoldMessenger.of(c)
              .showSnackBar(const SnackBar(content: Text('UPI ID saved')));
        }
      }
    });

Future<void> pay(
  BuildContext c,
  DashboardRepository repo,
  Balance b,
) => guarded(c, () async {
  final api = Payments(repo);
  final max = await api.available(b);
  if (!c.mounted) return;
  if (max <= 0) {
    ScaffoldMessenger.of(c).showSnackBar(
      const SnackBar(content: Text('No unreserved amount available.')),
    );
    return;
  }
  final form = GlobalKey<FormState>();
  var amount = max;
  final method = await prompt<String>(
    c,
    'Settle ${rupees(max)}',
    Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Pay ${b.person} for ${b.group} or report a transfer already sent.',
          ),
          TextFormField(
            initialValue: decimal(max),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount (₹)'),
            validator: (s) {
              amount = parsePayment(s ?? '') ?? 0;
              return amount > 0 && amount <= max
                  ? null
                  : 'Enter ₹0.01 to ${rupees(max)}';
            },
          ),
        ],
      ),
    ),
    (d) => [
      choice(d, 'Cancel'),
      for (final m in ['Mark as paid', 'Pay via UPI'])
        TextButton(
          onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(d, m);
          },
          child: Text(m),
        ),
    ],
  );
  if (method == null || !c.mounted) return;
  if (method == 'Pay via UPI') {
    final String id = (await api.call(
      '${b.groupId}/receiving-upi/${b.personId}',
    ))['upiId'];
    if (!c.mounted) return;
    if (id.isEmpty) {
      ScaffoldMessenger.of(c).showSnackBar(
        const SnackBar(content: Text('Recipient has no receiving UPI ID.')),
      );
      return;
    }
    final uri = Uri.parse(
      'upi://pay?pa=${Uri.encodeComponent(id)}&pn=${Uri.encodeComponent(b.person)}&am=${decimal(amount)}&cu=INR',
    );
    var failed = false;
    while (true) {
      if (!c.mounted) return;
      final action = await prompt<String>(
        c,
        'Pay via UPI',
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${b.person} · ${b.group} · ${rupees(amount)}',
              style: heading,
            ),
            Text(
              failed
                  ? 'No UPI app available. Scan or copy below.'
                  : 'Verify the recipient in your UPI app, then return here.',
            ),
            SizedBox.square(
              dimension: 180,
              child: QrImageView(
                data: uri.toString(),
                size: 180,
                backgroundColor: Colors.white,
              ),
            ),
            SelectableText(id),
            TextButton.icon(
              icon: const Icon(Icons.copy),
              onPressed: () => Clipboard.setData(ClipboardData(text: id)),
              label: const Text('Copy UPI ID'),
            ),
          ],
        ),
        (d) => [
          choice(d, 'Back'),
          choice(d, 'Already sent', 'sent'),
          choice(d, 'Open UPI app', 'open'),
        ],
      );
      if (action == null) return;
      if (action == 'sent') break;
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) break;
      } catch (_) {}
      failed = true;
    }
  }
  if (!c.mounted) return;
  final sent = await prompt<bool>(
    c,
    'Did you send ${rupees(amount)}?',
    Text(
      'Only mark a successful payment. ${b.person} still needs to confirm receipt for ${b.group}.',
    ),
    (d) => [choice(d, 'Not yet'), choice(d, 'Mark as paid', true)],
  );
  if (sent != true) return;
  final body = {
    'id': const Uuid().v4(),
    'receiverId': b.personId,
    'amountPaise': amount,
  };
  try {
    await api.call('${b.groupId}/settlements', body);
  } on Exception catch (e) {
    if (e is Failure && e.status != 0) rethrow;
    await api.call('${b.groupId}/settlements', body);
  } finally {
    ledgerChanges.value++;
  }
});

Future<void> reviewPayment(
  BuildContext c,
  DashboardRepository repo,
  Balance b,
) => guarded(c, () async {
  final incoming = b.incoming!;
  final summary = '${b.person} · ${b.group} · ${rupees(b.amount)}';
  final action = await prompt<String>(
    c,
    incoming ? 'Confirm Payment Receipt' : 'Awaiting confirmation',
    Text(
      incoming
          ? '$summary\nConfirm only after checking your account.'
          : summary,
    ),
    (d) => [
      choice(d, 'Back'),
      if (incoming) choice(d, 'Reject', 'REJECTED'),
      choice(
        d,
        incoming ? 'Confirm receipt' : 'Cancel payment',
        incoming ? 'CONFIRMED' : 'CANCELLED',
      ),
    ],
  );
  if (action == null || !c.mounted) return;
  String? reason;
  if (action == 'REJECTED') {
    reason = await Navigator.push<String>(
      c,
      MaterialPageRoute(builder: (_) => RejectPayment(summary)),
    );
    if (reason == null) return;
  }
  await Payments(repo).call('${b.groupId}/settlements/${b.id}', {
    'status': action,
    'reason': ?reason,
  });
  ledgerChanges.value++;
  if (c.mounted && action == 'CONFIRMED') {
    await prompt<void>(
      c,
      'Payment confirmed',
      Text(summary),
      (d) => [choice(d, 'Done')],
    );
  }
});

class RejectPayment extends StatefulWidget {
  final String summary;
  const RejectPayment(this.summary, {super.key});
  @override
  State<RejectPayment> createState() => _RejectPaymentState();
}

class _RejectPaymentState extends State<RejectPayment> {
  String? selected;
  String note = '';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reject Settlement')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Let the sender know why'),
          Card(
            child: ListTile(
              title: Text(widget.summary),
              subtitle: const Text('Pending'),
            ),
          ),
          const Text('Select a Reason', style: heading),
          for (final s in [
            'Payment not received yet',
            'Amount does not match',
            'Sent to wrong UPI ID',
            'Other reason',
          ])
            ListTile(
              leading: Icon(
                selected == s
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              title: Text(s),
              selected: selected == s,
              onTap: () => setState(() => selected = s),
            ),
          TextField(
            maxLength: 400,
            decoration: const InputDecoration(labelText: 'Note to sender'),
            onChanged: (v) => setState(() => note = v.trim()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: clay),
            onPressed:
                selected == null || selected == 'Other reason' && note.isEmpty
                ? null
                : () => Navigator.pop(
                    context,
                    [selected, if (note.isNotEmpty) note].join(' · '),
                  ),
            child: const Text('Confirm Rejection'),
          ),
          choice(context, 'Cancel'),
        ],
      ),
    ),
  );
}
