import 'package:material_ui/material_ui.dart';

/// Calendar-only bill dates retain the selected day. Instants use device time.
String ledgerDate(BuildContext context, String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  final local = parsed.toLocal();
  final format = MaterialLocalizations.of(context);
  final day = format.formatShortDate(local);
  if (!raw.contains('T')) return day;
  final time = TimeOfDay.fromDateTime(local).format(context);
  return '$day · $time';
}
