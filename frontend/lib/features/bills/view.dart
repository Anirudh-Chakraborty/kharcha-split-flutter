import '../../ledger_date.dart';
import '../../brand.dart';
import '../dashboard/dashboard.dart';

import 'package:material_ui/material_ui.dart';

import '../groups/repository.dart';
import '../auth/repository.dart';
import 'draft.dart';

class Bills extends StatefulWidget {
  final GroupRepository repo;
  final Group group;
  final VoidCallback refresh;
  final bool create, embedded;
  const Bills(
    this.repo,
    this.group,
    this.refresh, {
    this.create = false,
    this.embedded = false,
    super.key,
  });
  @override
  State<Bills> createState() => _BillsState();
}

class _BillsState extends State<Bills> {
  List<Data>? rows;
  Data? detail;
  Draft? draft;
  bool busy = false;
  bool splitting = false;
  bool validateFields = false;
  final amountFocus = FocusNode();
  final descriptionFocus = FocusNode();
  @override
  void dispose() {
    amountFocus.dispose();
    descriptionFocus.dispose();
    super.dispose();
  }

  String? error;
  Group get group => widget.group;
  @override
  void initState() {
    super.initState();
    if (widget.create) {
      draft = Draft(group, null);
    } else {
      load();
    }
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.repo.bills(group.id);
      if (mounted) setState(() => rows = result);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not load bills. Check your connection.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit({bool deleting = false}) async {
    if (busy) return;
    if (deleting) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete bill?'),
          content: const Text(
            'This removes the bill from group balances. Its audit history is kept.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (deleting) {
        await widget.repo.deleteBill(group.id, detail!);
      } else {
        final body = draft!.payload();
        final box = widget.repo.auth.repo.outbox;
        if (body['version'] == 0 && box != null) {
          await box.enqueue(group.id, group.name, body);
          await box.sync();
          if (mounted && box.items[body['id']]?['state'] != 'Synchronized') {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Saved on device. Check Profile → Offline Bill Queue.',
                ),
              ),
            );
          }
        } else {
          await widget.repo.saveBill(group.id, body);
        }
      }
      widget.refresh();
      if (!mounted) return;
      if (widget.create) {
        Navigator.pop(context);
        return;
      }
      setState(() {
        detail = null;
        splitting = false;
        draft = null;
        rows = null;
      });
      await load();
    } on FormatException catch (e) {
      error = e.message;
    } on Failure catch (e) {
      error = switch (e.status) {
        403 => 'Only the creator can change this bill. Check group membership.',
        409 =>
          'Bill conflict. Refresh history and check for protected payments.',
        400 => 'Check the bill fields and active members.',
        _ => 'Save failed. Check history before retrying.',
      };
    } catch (_) {
      error = 'Check your connection and bill history before retrying.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void back() {
    validateFields = false;
    if (splitting) {
      setState(() {
        splitting = false;
        error = null;
      });
      return;
    }
    if (widget.create || draft == null && detail == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      error = null;
      if (draft != null) {
        draft = null;
      } else {
        detail = null;
      }
    });
  }

  Widget heading(String title) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
  );
  Widget money(int n) => Text(
    rupees(n),
    semanticsLabel: '${n ~/ 100} rupees and ${n % 100} paise',
    style: const TextStyle(fontWeight: FontWeight.bold),
  );
  List<Widget> form(Draft d) {
    Map<String, int>? shares;
    String? warning;
    try {
      shares = d.preview();
    } on FormatException catch (e) {
      warning = e.message;
    }
    final invalidAmount = (hundredths(d.amount) ?? 0) <= 0;
    final missingDescription = d.fields['description']!.trim().isEmpty;
    return [
      if (!splitting) ...[
        heading(group.name),
        TextFormField(
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: pine,
          ),
          focusNode: amountFocus,
          initialValue: d.amount,
          decoration: InputDecoration(
            errorMaxLines: 3,
            errorText: validateFields && invalidAmount
                ? 'Enter a positive amount with up to two decimals.'
                : null,
            labelText: 'Amount (₹)',
            prefixText: '₹ ',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (v) => setState(() => d.amount = v),
        ),
        const SizedBox(height: 16),
        for (final e in {
          'description': 'Description',
          'merchant': 'Merchant (optional)',
          'paymentMode': 'Payment mode (optional)',
          'note': 'Notes (optional)',
        }.entries)
          TextFormField(
            focusNode: e.key == 'description' ? descriptionFocus : null,
            initialValue: d.fields[e.key],
            maxLength: const {
              'description': 255,
              'merchant': 150,
              'paymentMode': 50,
              'note': 4000,
            }[e.key],
            decoration: InputDecoration(
              labelText: e.value,
              errorText:
                  e.key == "description" && validateFields && missingDescription
                  ? "Enter a description."
                  : null,
            ),
            onChanged: (v) => setState(() => d.fields[e.key] = v),
          ),
        DropdownButtonFormField<String>(
          initialValue: d.payer,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Paid by'),
          items: [
            for (final m in group.members)
              DropdownMenuItem(value: m.id, child: Text(m.name)),
          ],
          onChanged: (v) => setState(() => d.payer = v!),
        ),
        ListTile(
          title: Text(ledgerDate(context, d.date)),
          leading: const Icon(Icons.calendar_today),
          onTap: () async {
            final date = await showDatePicker(
              context: context,
              initialDate: DateTime.parse(d.date),
              firstDate: DateTime(1),
              lastDate: DateTime(9999, 12, 31),
            );
            if (mounted && date != null) {
              setState(() => d.date = date.toIso8601String().substring(0, 10));
            }
          },
        ),
        FilledButton.icon(
          icon: const Icon(Icons.call_split),
          label: const Text('Configure split'),
          onPressed: () {
            if (invalidAmount || missingDescription) {
              setState(() => validateFields = true);
              final focus = invalidAmount ? amountFocus : descriptionFocus;
              focus.requestFocus();
              Scrollable.ensureVisible(focus.context!, alignment: 0.2);
              return;
            }
            FocusScope.of(context).unfocus();
            setState(() {
              validateFields = false;
              error = null;
              splitting = true;
            });
          },
        ),
      ] else ...[
        heading(d.fields['description']!),
        money(hundredths(d.amount)!),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Equal')),
            ButtonSegment(value: false, label: Text('Percentage')),
          ],
          selected: {d.equal},
          onSelectionChanged: (s) => setState(() => d.equal = s.first),
        ),
        for (final m in group.members)
          Card(
            key: ValueKey(m.id),
            child: Column(
              children: [
                CheckboxListTile(
                  title: Text(m.name),
                  value: d.selected.contains(m.id),
                  onChanged: (v) => setState(() {
                    if (v!) {
                      d.selected.add(m.id);
                    } else {
                      d.selected.remove(m.id);
                    }
                  }),
                ),
                if (!d.equal && d.selected.contains(m.id))
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextFormField(
                      initialValue: d.percentages[m.id],
                      decoration: InputDecoration(labelText: '${m.name} (%)'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (v) => setState(() => d.percentages[m.id] = v),
                    ),
                  ),
              ],
            ),
          ),
        heading('Split preview'),
        if (warning != null) Text(warning),
        if (shares != null)
          for (final m in group.members)
            if (shares.containsKey(m.id))
              ListTile(title: Text(m.name), subtitle: money(shares[m.id]!)),
        FilledButton(
          onPressed: shares == null ? null : () => submit(),
          child: const Text('Save Bill'),
        ),
      ],
    ];
  }

  List<Widget> details(Data b) {
    final active = group.members.map((m) => m.id).toSet();
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(group.name),
              heading(b['description']),
              Text(
                rupees(b['amountPaise']),
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 28,
                  color: pine,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
      Text('Paid by ${b['payerName']} · ${ledgerDate(context, b['date'])}'),
      for (final k in ['merchant', 'paymentMode', 'note'])
        if ((b[k] ?? '') != '') ListTile(title: Text(k), subtitle: Text(b[k])),
      heading(b['method'] == 'EQUAL' ? 'Equal split' : 'Percentage split'),
      for (final p in b['participants'])
        ListTile(
          title: Text(p['name']),
          subtitle: money(p['amountPaise']),
          trailing: b['method'] == 'EQUAL'
              ? null
              : Text('${decimal(p['points'])}%'),
        ),
      if (group.members.any((m) => m.self && m.id == b['creatorId']))
        if (active.contains(b['payerId']) &&
            b['participants'].every((p) => active.contains(p['id']))) ...[
          FilledButton(
            onPressed: () => setState(() => draft = Draft(group, b)),
            child: const Text('Edit Bill'),
          ),
          TextButton(
            onPressed: () => submit(deleting: true),
            child: const Text('Delete Bill'),
          ),
        ] else
          const Text('This bill includes a former member.'),
    ];
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop:
        !busy &&
        !splitting &&
        (widget.create || detail == null && draft == null),
    onPopInvokedWithResult: (pop, _) {
      if (!pop && !busy) back();
    },
    child: Scaffold(
      appBar: widget.embedded && draft == null && detail == null
          ? null
          : AppBar(
              backgroundColor: const Color(0xff123d34),
              foregroundColor: Colors.white,
              leading: BackButton(onPressed: busy ? null : back),
              title: Text(
                splitting
                    ? "Split Configuration"
                    : draft != null
                    ? (detail == null ? 'Add Bill' : 'Edit Bill')
                    : detail != null
                    ? 'Bill Details'
                    : 'Group Expenses',
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(),
            if (error != null) Semantics(liveRegion: true, child: Text(error!)),
            Expanded(
              child: AbsorbPointer(
                absorbing: busy,
                child: SingleChildScrollView(
                  key: ValueKey((draft, splitting, detail)),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    key: ValueKey((draft, splitting)),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (draft != null)
                        ...form(draft!)
                      else if (detail != null)
                        ...details(detail!)
                      else ...[
                        heading('Expense history'),
                        FilledButton(
                          onPressed: () => setState(() {
                            error = null;
                            draft = Draft(group, null);
                          }),
                          child: const Text('Add Bill'),
                        ),
                        if (rows == null && !busy)
                          TextButton(
                            onPressed: load,
                            child: const Text('Retry'),
                          ),
                        if (rows?.isEmpty == true)
                          const Text('No shared bills yet.'),
                        for (final b in rows ?? <Data>[])
                          Card(
                            child: ListTile(
                              leading: const Icon(
                                Icons.receipt_long,
                                color: pine,
                              ),
                              title: Text(b['description']),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "${ledgerDate(context, b['date'])} · ${b['payerName']}",
                                  ),
                                  money(b['amountPaise']),
                                ],
                              ),
                              onTap: () => setState(() => detail = b),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
