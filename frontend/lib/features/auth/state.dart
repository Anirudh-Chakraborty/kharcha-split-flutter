import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/widgets.dart';

import 'repository.dart';

enum Screen {
  splash,
  welcome,
  login,
  register,
  verify,
  resend,
  link,
  forgot,
  reset,
  account,
}

class AuthState extends ChangeNotifier {
  final AuthRepository repo;
  AuthState(this.repo);
  Screen screen = Screen.splash;
  bool busy = false;
  String? message, name;
  void rename(String value) {
    if (screen == Screen.account) {
      name = value;
      notifyListeners();
    }
  }

  void go(Screen next) {
    if (busy || next == Screen.account) return;
    screen = next;
    message = null;
    notifyListeners();
  }

  void back() => go(switch (screen) {
    Screen.reset => Screen.forgot,
    Screen.verify ||
    Screen.link ||
    Screen.resend ||
    Screen.forgot => Screen.login,
    _ => Screen.welcome,
  });
  Future<void> submit([Data fields = const {}]) async {
    if (busy) return;
    busy = true;
    message = null;
    notifyListeners();
    try {
      if (fields['google'] == true || screen == Screen.link) {
        name = await repo.google(fields['password']);
        screen = Screen.account;
        return;
      }
      switch (screen) {
        case Screen.splash:
        case Screen.account when fields['check'] == true:
          name = await repo.restore(startup: screen == Screen.splash);
          screen = name == null ? Screen.welcome : Screen.account;
        case Screen.login:
          name = await repo.authenticate(screen.name, fields);
          screen = Screen.account;
        case Screen.register:
        case Screen.resend:
          await repo.recover(
            screen == Screen.register ? 'register' : 'resend-verification',
            fields,
          );
          screen = Screen.verify;
        case Screen.verify:
          await repo.recover('verify-email', fields);
          screen = Screen.login;
          message = 'Email verified. Sign in to continue.';
        case Screen.link:
          break;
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
      if (e.status == 409 && fields['google'] == true) screen = Screen.link;
      message = e.message;
    } catch (error) {
      message = switch (error) {
        PlatformException() || MissingPluginException() =>
          'Unable to access secure storage. Try again.',
        IOException() ||
        http.ClientException() ||
        TimeoutException() => 'Check your network connection and try again.',
        _ => 'Unable to complete the request. Try again.',
      };
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
