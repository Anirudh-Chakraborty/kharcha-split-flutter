import '../offline/outbox.dart';

import "dart:io" show Platform;

import "package:flutter/services.dart";

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

typedef Data = Map<String, dynamic>;

class Failure implements Exception {
  final int status;
  final String message;
  const Failure(this.status, this.message);
}

class Api {
  final http.Client client;
  Api(this.client);
  static const base = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/auth',
  );
  Future<Data> call(String path, {Data? body, String? access}) async {
    final url = Uri.parse('$base/$path');
    if (!kDebugMode && url.scheme != 'https') {
      throw const Failure(0, 'Configure a secure API URL.');
    }
    final req = http.Request(body == null ? 'GET' : 'POST', url)
      ..followRedirects = false;
    req.headers['Content-Type'] = 'application/json';
    if (access != null) req.headers['Authorization'] = 'Bearer $access';
    if (body != null) req.bodyBytes = utf8.encode(jsonEncode(body));
    final r = await client
        .send(req)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 12));
    if (r.statusCode >= 300) {
      if (path.startsWith('../groups')) {
        String? code;
        try {
          code = (jsonDecode(r.body) as Data)['code'] as String?;
        } catch (_) {}
        throw Failure(r.statusCode, switch (code) {
          'ALREADY_MEMBER' => 'You are already a member.',
          'OUTSTANDING' =>
            'Clear every balance and pending settlement before leaving.',
          'ADMIN_REQUIRED' => 'The group creator must remain admin.',
          'FORBIDDEN' => 'You don’t have access to this action.',
          'INVALID_INVITE' => 'This invitation is invalid or revoked.',
          'INVALID_INPUT' => 'Check the group name or invitation code.',
          'UNAUTHORIZED' => 'Please sign in again.',
          _ => 'Group request failed. Try again.',
        });
      }
      throw Failure(r.statusCode, switch (r.statusCode) {
        401 =>
          path.startsWith('google')
              ? 'Google sign-in failed. Check your account and credentials.'
              : 'Email or password is incorrect or verification is pending.',
        409 =>
          'Verify your email first, then link with your existing password.',
        429 => 'Too many attempts. Try again in a minute.',
        400 =>
          path == 'reset-password' || path == 'verify-email'
              ? 'Invalid or expired code. Request another.'
              : 'Check your details and try again.',
        _ => 'Service unavailable. Try again.',
      });
    }
    return r.bodyBytes.isEmpty
        ? {}
        : jsonDecode(utf8.decode(r.bodyBytes)) as Data;
  }
}

class AuthRepository {
  final Api api;
  final FlutterSecureStorage storage;
  AuthRepository(this.api, this.storage);
  static const key = 'kharcha.session';

  Outbox? outbox;
  void bind(String? id) {
    if (outbox?.owner != id) outbox = id == null ? null : Outbox(this, id);
  }

  String? email;
  Future<Data> authenticatedGet(String path) => authenticated(path);
  Future<Data> authenticated(String path, {Data? body, String? owner}) async {
    final raw = await storage.read(key: key);
    if (raw == null) throw const Failure(401, 'Session expired.');
    if (owner != null &&
        (outbox?.owner != owner || jsonDecode(raw)['user']?['id'] != owner)) {
      throw const Failure(401, "Account changed");
    }
    return api.call(path, body: body, access: jsonDecode(raw)['access']);
  }

  Future<void>? _initialization;

  Future<String> google(String? password) async {
    const id = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
    if (id.isEmpty) throw const Failure(0, 'Google sign-in is not configured.');
    final google = GoogleSignIn.instance;
    String? token;
    try {
      await (_initialization ??= google.initialize(serverClientId: id));
      token = (await google.authenticate()).authentication.idToken;
    } catch (_) {
      throw const Failure(0, 'Google sign-in cancelled or unavailable.');
    }
    if (token == null) throw const Failure(0, 'Google sign-in failed.');
    return authenticate(password == null ? 'google' : 'google/link', {
      'idToken': token,
      'password': ?password,
    });
  }

  Future<String> authenticate(String action, Data fields) async {
    final data = await api.call(action, body: fields);
    if (action != "refresh") await clearPush();
    email = data['user']['email'] as String?;
    final name = data['user']['fullName'] as String;
    await storage.write(
      key: key,
      value: jsonEncode({
        'user': data['user'],
        'access': data['accessToken'],
        'refresh': data['refreshToken'],
      }),
    );
    bind(data['user']['id']);
    return name;
  }

  Future<String?> restore() async {
    final raw = await storage.read(key: key);
    if (raw == null) return null;
    final session = jsonDecode(raw);
    try {
      final user = await api.call('me', access: session['access']);
      if (user['id'] != null) {
        if (session['user']?['id'] != user['id']) await clearPush();
        session['user'] = user;
        await storage.write(key: key, value: jsonEncode(session));
        bind(user['id']);
      }
      email = user['email'] as String?;
      return user['fullName'] as String;
    } on Failure catch (e) {
      if (e.status != 401) rethrow;
      try {
        return await authenticate('refresh', {
          'refreshToken': session['refresh'],
        });
      } on Failure catch (error) {
        if (error.status != 401) rethrow;
        await storage.delete(key: key);
        await clearPush();
        throw const Failure(401, 'Session expired. Please sign in again.');
      }
    } catch (_) {
      if (session['user']?['id'] == null) rethrow;
      bind(session['user']['id']);
      email = session['user']['email'];
      return session['user']['fullName'];
    }
  }

  Future<void> clearPush() async {
    bind(null);
    if (!Platform.isAndroid) return;
    try {
      await const MethodChannel("kharcha/push")
          .invokeMethod<void>("clearBalances");
      await const MethodChannel("kharcha/push").invokeMethod<void>("clear");
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  Future<bool> logout() async {
    await clearPush();
    email = null;
    final raw = await storage.read(key: key);
    await storage.delete(key: key);
    if (raw == null) return true;
    try {
      await api.call(
        'logout',
        body: {'refreshToken': jsonDecode(raw)['refresh']},
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> recover(String action, Data fields) async {
    await api.call(action, body: fields);
  }
}
