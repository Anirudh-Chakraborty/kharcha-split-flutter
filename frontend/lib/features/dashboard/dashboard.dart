import '../auth/repository.dart';
import '../auth/state.dart';

class Balance {
  final String group, person, groupId, personId;
  final int amount;
  final String? id;
  final bool? incoming;
  Balance(Data row, Map<String, String> groups, {bool pending = false})
    : id = row['id'],
      personId = row['personId'],
      groupId = row['groupId'],
      group = groups[row['groupId']]!,
      person = row['personName'] as String,
      amount = row['amountPaise'] as int,
      incoming = pending ? row['incoming'] as bool : null;
}

class Dashboard {
  final int owe, owed, net;
  final Map<String, String> groups;
  late final List<Balance> debts, pending;

  Dashboard(Data json)
    : owe = json['owePaise'] as int,
      owed = json['owedPaise'] as int,
      net = json['netPaise'] as int,
      groups = {
        for (final g in json['groups'] as List)
          g['groupId'] as String: g['groupName'] as String,
      } {
    debts = [for (final row in json['debts'] as List) Balance(row, groups)];
    pending = [
      for (final row in json['pending'] as List)
        Balance(row, groups, pending: true),
    ];
  }
}

class DashboardRepository {
  final AuthState auth;
  DashboardRepository(this.auth);

  Future<Data> fetchDashboard() => _get('../dashboard');
  Future<Dashboard> load() async => Dashboard(await _get('../dashboard'));

  Future<Dashboard> balances(String? group) async => Dashboard(
    await _get(group == null ? '../balances' : '../groups/$group/balances'),
  );

  Future<Breakdown> details(Balance pair) async => Breakdown(
    await _get('../groups/${pair.groupId}/balances/${pair.personId}'),
  );

  Future<Data> _get(String path) async {
    Future<Data> fetch() => auth.repo.authenticatedGet(path);
    try {
      return await fetch();
    } on Failure catch (e) {
      if (e.status != 401 || auth.busy || auth.screen != Screen.account) {
        rethrow;
      }
      await auth.submit({'check': true});
      if (auth.screen != Screen.account || auth.message != null) rethrow;
      return fetch();
    }
  }
}

String rupees(int paise) {
  final digits = paise.abs().toString().padLeft(3, '0');
  final whole = digits.substring(0, digits.length - 2);
  final cents = digits.substring(digits.length - 2);
  final out = StringBuffer(paise < 0 ? '−₹' : '₹');
  for (var i = 0; i < whole.length; i++) {
    final remaining = whole.length - i;
    if (i > 0 && remaining >= 3 && remaining.isOdd) out.write(',');
    out.write(whole[i]);
  }
  if (cents != '00') out.write('.$cents');
  return out.toString();
}

class Breakdown {
  final int amount;
  final String person;
  final List<Contribution> entries;
  Breakdown(Data data)
    : amount = data['amountPaise'],
      person = data['personName'],
      entries = [for (final row in data['entries']) Contribution(row)];
}

class Contribution {
  final String description, date;
  final int delta;
  final bool repayment;
  Contribution(Data row)
    : description = row['description'],
      date = row['entryDate'],
      delta = row['delta'],
      repayment = row['kind'] == 'CONFIRMED';
}
