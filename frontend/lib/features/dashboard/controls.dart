import 'package:material_ui/material_ui.dart';

import '../../brand.dart';
import 'dashboard.dart';

const mint = Color(0xffe8f3ec);
const clay = Color(0xff805348);
const heading = TextStyle(
  fontFamily: 'Manrope',
  fontSize: 20,
  fontWeight: FontWeight.w700,
  color: pine,
);

class LedgerHeader extends StatelessWidget implements PreferredSizeWidget {
  final int? net;
  final String name;
  final VoidCallback profile;
  const LedgerHeader(this.net, this.name, this.profile, {super.key});
  @override
  Size get preferredSize => const Size.fromHeight(72);
  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 72,
    backgroundColor: pine,
    foregroundColor: Colors.white,
    titleSpacing: 16,
    title: Row(
      children: [
        logo(36),
        const SizedBox(width: 8),
        const Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'Kharcha',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ),
        if (net != null)
          Flexible(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(24),
              ),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Net ${net! > 0 ? '+' : ''}${rupees(net!)}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        IconButton(
          tooltip: 'Open profile',
          onPressed: profile,
          icon: CircleAvatar(
            radius: 17,
            backgroundColor: mint,
            child: Text(
              name
                  .trim()
                  .split(RegExp(r'\s+'))
                  .where((s) => s.isNotEmpty)
                  .take(2)
                  .map((s) => s.characters.first)
                  .join()
                  .toUpperCase(),
              style: const TextStyle(fontSize: 13, color: pine),
            ),
          ),
        ),
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  final Widget child;
  const Panel(this.child, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xffe2e7e3)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class Metric extends StatelessWidget {
  final String label, value;
  final Color color;
  const Metric(this.label, this.value, {this.color = pine, super.key});
  @override
  Widget build(BuildContext context) => Expanded(
    child: Panel(
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (value.contains('₹'))
                  Icon(
                    color == clay ? Icons.arrow_upward : Icons.arrow_downward,
                    size: 16,
                    color: color,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: heading.copyWith(fontSize: 24, color: color),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class Shortcut extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback action;
  const Shortcut(this.label, this.icon, this.action, {super.key});
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: action,
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
    ),
    child: Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: pine),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    ),
  );
}

class Notice extends StatelessWidget {
  final String message;
  final VoidCallback? retry;
  const Notice(this.message, {this.retry, super.key});
  @override
  Widget build(BuildContext context) => Panel(
    Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(
            retry == null ? Icons.receipt_long : Icons.cloud_off,
            color: pine,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (retry != null)
            TextButton(onPressed: retry, child: const Text('Retry')),
        ],
      ),
    ),
  );
}

Future<bool> confirmAction(BuildContext context, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$action?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class SearchInput extends StatelessWidget {
  final String label, initialValue;
  final ValueChanged<String> onChanged;
  const SearchInput({
    super.key,
    required this.label,
    required this.initialValue,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: initialValue,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: const Icon(Icons.search),
    ),
    onChanged: onChanged,
  );
}

class SummaryBand extends StatelessWidget {
  final List<Widget> children;
  const SummaryBand({required this.children, super.key});
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: pine,
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(14)),
    ),
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
    child: Row(children: children),
  );
}
