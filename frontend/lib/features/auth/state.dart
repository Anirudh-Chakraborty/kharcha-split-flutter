import 'package:flutter/widgets.dart';

import 'repository.dart';

enum Screen { splash, welcome, login, register, forgot, reset, account }

class AuthState extends ChangeNotifier {
  final AuthRepository repo;
  AuthState(this.repo);
  Screen screen = Screen.splash;
  bool busy = false;
  String? message, name;
  void go(Screen next) {
    if (busy || next == Screen.account) return;
    screen = next;
    message = null;
    notifyListeners();
  }

  void back() => go(switch (screen) {
    Screen.reset => Screen.forgot,
    Screen.forgot => Screen.login,
    _ => Screen.welcome,
  });
  Future<void> submit([Data fields = const {}]) async {
    if (busy) return;
    busy = true;
    message = null;
    notifyListeners();
    try {
      switch (screen) {
        case Screen.splash:
        case Screen.account when fields['check'] == true:
          name = await repo.restore();
          screen = name == null ? Screen.welcome : Screen.account;
        case Screen.login:
        case Screen.register:
          name = await repo.authenticate(screen.name, fields);
          screen = Screen.account;
        case Screen.forgot:
          await repo.recover('forgot-password', fields);
          screen = Screen.reset;
        case Screen.reset:
          await repo.recover('reset-password', fields);
          screen = Screen.login;
          message = 'Password updated. Sign in to continue.';
        case Screen.account:
          final revoked = await repo.logout();
          name = null;
          screen = Screen.welcome;
          if (!revoked) {
            message =
                'Signed out locally. Server logout could not be confirmed.';
          }
        case Screen.welcome:
          break;
      }
    } on Failure catch (e) {
      if (e.status == 401 &&
          (screen == Screen.splash || screen == Screen.account)) {
        name = null;
        screen = Screen.login;
      }
      message = e.message;
    } catch (_) {
      message = 'Unable to connect or access secure storage. Try again.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
