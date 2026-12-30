import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../auth/repository.dart';

class Outbox extends ChangeNotifier {
  final AuthRepository repo;
  final String owner;
  Outbox(this.repo, this.owner);
  String get prefix => 'bill.$owner.';
  final Map<String, Data> items = {};
  final Set<String> sending = {};
  bool loaded = false, running = false;
  String? error;
  bool get active => repo.outbox == this;
  Future<void> store(String id, Data row) async {
    await repo.storage.write(key: '$prefix$id', value: jsonEncode(row));
    items[id] = row;
    notifyListeners();
  }

  Future<void> enqueue(String group, String name, Data body) async {
    if (!active) throw StateError('Account changed');
    final id = body['id'] as String;
    if (await repo.storage.read(key: '$prefix$id') != null) {
      throw const FormatException('Already queued. Check Offline Bill Queue.');
    }
    await store(id, {
      'group': group,
      'name': name,
      'body': body,
      'state': 'Pending',
    });
  }

  Future<void> discard(String id) async {
    if (sending.contains(id) || items[id]?['state'] == 'Synchronized') return;
    items.remove(id);
    try {
      await repo.storage.delete(key: '$prefix$id');
    } catch (_) {
      loaded = false;
      error = 'Could not remove bill. Reload the queue.';
    }
    notifyListeners();
  }

  Future<bool> sync({String? retry}) async {
    if (running || !active) return false;
    running = true;
    bool changed = false;
    try {
      error = null;
      if (!loaded) {
        final all = await repo.storage.readAll();
        for (final e in all.entries) {
          if (e.key.startsWith(prefix)) {
            items[e.key.substring(prefix.length)] = jsonDecode(e.value);
          }
        }
        loaded = true;
      }
      for (final id in items.keys.toList()) {
        final row = items[id];
        if (!active ||
            row == null ||
            row['state'] == 'Synchronized' ||
            (retry == null && row['state'] == 'Failed') ||
            (retry != null && retry != 'all' && retry != id)) {
          continue;
        }
        sending.add(id);
        notifyListeners();
        try {
          Data next;
          try {
            final result = await repo.authenticated(
              "../groups/${row['group']}/bills/sync",
              body: row['body'],
              owner: owner,
            );
            if (result['id'] != id) throw const FormatException();
            changed = true;
            next = {...row, 'state': 'Synchronized', 'error': null};
          } on Failure catch (e) {
            final transient =
                e.status >= 500 || [0, 401, 408, 429].contains(e.status);
            next = {
              ...row,
              'state': transient ? 'Pending' : 'Failed',
              'error': switch (e.status) {
                400 => 'Check members and split rules.',
                403 => 'Check group access.',
                409 => 'Bill ID conflict. Check history.',
                401 => 'Refresh your session.',
                _ => 'Server unavailable. Try again.',
              },
            };
          } catch (_) {
            next = {
              ...row,
              'state': 'Pending',
              'error': 'Connection interrupted. Will retry.',
            };
          }
          await store(id, next);
        } finally {
          sending.remove(id);
        }
      }
    } catch (_) {
      error = 'Could not access saved bills. Retry to reload.';
    } finally {
      running = false;
      notifyListeners();
    }
    return changed;
  }
}
