import 'dart:math';

import '../auth/repository.dart';
import '../groups/repository.dart';

int? hundredths(String raw) {
  final text = raw.trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) return null;
  final parts = text.split('.');
  return int.tryParse(
    parts.first + (parts.length == 1 ? '00' : parts.last.padRight(2, '0')),
  );
}

String decimal(int n) => '${n ~/ 100}.${(n % 100).toString().padLeft(2, '0')}';

Map<String, int> allocate(int amount, Map<String, int> weights, bool equal) {
  final scale = equal ? weights.length : 10000;
  if (amount <= 0 ||
      weights.isEmpty ||
      weights.values.any((w) => w < 0 || w > scale || (equal && w != 1)) ||
      weights.values.reduce((a, b) => a + b) != scale) {
    throw const FormatException(
      'Choose participants and allocate exactly 100%.',
    );
  }
  int residue(String id) => amount % scale * weights[id]! % scale;
  final ids = weights.keys.toList()
    ..sort((a, b) {
      final byFraction = residue(b).compareTo(residue(a));
      return byFraction == 0 ? a.compareTo(b) : byFraction;
    });
  final result = {
    for (final id in ids)
      id:
          amount ~/ scale * weights[id]! +
          (amount % scale * weights[id]!) ~/ scale,
  };
  final left = amount - result.values.reduce((a, b) => a + b);
  for (final id in ids.take(left)) {
    result[id] = result[id]! + 1;
  }
  return result;
}

String newId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = 64 | (bytes[6] & 15);
  bytes[8] = 128 | (bytes[8] & 63);
  final h = bytes.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

class Draft {
  final Group group;
  final Data? original;
  late final String id = original?['id'] ?? newId();
  late String payer =
      original?['payerId'] ?? group.members.firstWhere((m) => m.self).id;
  late String date =
      original?['date'] ?? DateTime.now().toIso8601String().substring(0, 10);
  late bool equal = original?['method'] != 'PERCENTAGE';
  late String amount = original == null
      ? ''
      : decimal(original!['amountPaise']);
  final fields = <String, String>{};
  final selected = <String>{};
  final percentages = <String, String>{};
  Draft(this.group, this.original) {
    for (final key in ['description', 'merchant', 'paymentMode', 'note']) {
      fields[key] = original?[key] ?? '';
    }
    if (original == null) {
      selected.addAll(group.members.map((m) => m.id));
    } else {
      for (final p in original!['participants']) {
        selected.add(p['id']);
        if (!equal) percentages[p['id']] = decimal(p['points']);
      }
    }
  }
  Map<String, int> get weights => {
    for (final id in selected)
      id: equal ? 1 : hundredths(percentages[id] ?? '') ?? -1,
  };
  Map<String, int> preview() {
    final value = hundredths(amount);
    if (value == null || value <= 0) {
      throw const FormatException(
        'Enter a positive amount with up to two decimals.',
      );
    }
    return allocate(value, weights, equal);
  }

  Data payload() {
    preview();
    if (fields['description']!.trim().isEmpty) {
      throw const FormatException('Enter a description.');
    }
    return {
      ...fields,
      'id': id,
      'version': original?['version'] ?? 0,
      'amountPaise': hundredths(amount),
      'payerId': payer,
      'date': date,
      'method': equal ? 'EQUAL' : 'PERCENTAGE',
      'participants': [
        for (final e in weights.entries) {'id': e.key, 'points': e.value},
      ],
    };
  }
}
