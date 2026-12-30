import 'dart:convert';

import '../auth/repository.dart';
import '../auth/state.dart';

class Member {
  final String id;
  final String name;
  final bool admin, self;
  Member(Data d)
    : id = d['id'] ?? '',
      name = d['fullName'],
      admin = d['admin'],
      self = d['self'];
}

class Group {
  final String id, name;
  final String? code, link;
  final bool admin;
  final List<Member> members;
  Group(Data d)
    : id = d['groupId'],
      name = d['groupName'],
      admin = d['admin'],
      code = d['code'],
      link = d['link'],
      members = [for (final m in d['members']) Member(m)];
}

class Preview {
  final String name, creator, code;
  final int count;
  Preview(Data d, this.code)
    : name = d['groupName'],
      creator = d['creatorName'],
      count = d['memberCount'];
}

class GroupRepository {
  final AuthState auth;
  GroupRepository(this.auth);
  Future<Data> _request(String path, [Data? body]) async {
    Future<Data> fetch() =>
        auth.repo.authenticated('../groups$path', body: body);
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

  Future<Group> details(String id) async {
    final box = auth.repo.outbox;
    final key = 'members.${box?.owner}.$id';
    Data data;
    try {
      data = await _request('/$id');
    } catch (e) {
      if (box == null || !box.active || e is Failure) rethrow;
      final raw = await auth.repo.storage.read(key: key);
      if (raw == null) rethrow;
      return Group(jsonDecode(raw));
    }
    if (box != null && box.active) {
      await auth.repo.storage.write(
        key: key,
        value: jsonEncode(
          {...data}
            ..remove('code')
            ..remove('link'),
        ),
      );
    }
    return Group(data);
  }

  Future<Group> create(String name) async =>
      Group(await _request('', {'name': name}));
  Future<Preview> preview(String input) async {
    final code = input
        .trim()
        .replaceFirst(RegExp(r'^kharcha://join/'), '')
        .toUpperCase();
    if (!RegExp(r'^[A-F0-9]{20}$').hasMatch(code)) {
      throw const Failure(400, 'Enter a valid invitation code or link.');
    }
    return Preview(await _request('/preview', {'code': code}), code);
  }

  Future<Group> join(Preview p) async =>
      Group(await _request('/join', {'code': p.code}));
  Future<Group> rotate(String id, bool regenerate) async =>
      Group(await _request('/$id/${regenerate ? "regenerate" : "revoke"}', {}));
  Future<void> leave(String id) async {
    await _request('/$id/leave', {});
  }

  Future<List<Data>> bills(String id) async =>
      List<Data>.from((await _request('/$id/bills'))['bills']);

  Future<Data> saveBill(String id, Data body) {
    final suffix = body['version'] == 0 ? '' : "/${body['id']}/edit";
    return _request('/$id/bills$suffix', body);
  }

  Future<Data> deleteBill(String id, Data bill) =>
      _request("/$id/bills/${bill['id']}/delete", {'version': bill['version']});
}
