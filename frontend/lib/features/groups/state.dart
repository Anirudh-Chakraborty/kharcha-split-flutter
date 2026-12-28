import 'package:flutter/foundation.dart';

import '../auth/repository.dart';
import 'repository.dart';

class GroupState extends ChangeNotifier {
  final GroupRepository repo;
  final VoidCallback refresh;
  GroupState(this.repo, this.refresh);
  Group? group;
  Preview? preview;
  bool busy = false;
  String? error;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void resetPreview() {
    preview = null;
    error = null;
    notifyListeners();
  }

  Future<bool> run(Future<void> Function() action) async {
    if (busy) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on Failure catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Check your connection and try again.';
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
    return false;
  }

  Future<bool> load(String id) => run(() async {
    group = await repo.details(id);
  });
  Future<bool> inspect(String input) => run(() async {
    preview = await repo.preview(input);
  });
  Future<bool> enter(String? name) => run(() async {
    group = name == null ? await repo.join(preview!) : await repo.create(name);
    refresh();
  });
  Future<bool> rotate(bool regenerate) => run(() async {
    group = await repo.rotate(group!.id, regenerate);
  });
  Future<bool> leave() => run(() async {
    await repo.leave(group!.id);
    refresh();
  });
}
