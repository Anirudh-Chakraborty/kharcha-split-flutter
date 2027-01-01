import 'package:material_ui/material_ui.dart';

import '../../brand.dart';
import '../dashboard/shell.dart';
import 'state.dart';

const motto = 'Record once. Calculate automatically. Settle transparently.';

class AuthView extends StatefulWidget {
  final AuthState state;
  const AuthView(this.state, {super.key});
  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> with WidgetsBindingObserver {
  AuthState get auth => widget.state;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) auth.submit();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && auth.screen == Screen.account) {
      auth.submit({'check': true});
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: auth,
    builder: (context, _) {
      final page = auth.screen;
      if (page == Screen.account) return DashboardShell(auth);
      final form = ![
        Screen.welcome,
        Screen.splash,
        Screen.account,
      ].contains(page);
      final (title, subtitle) = switch (page) {
        Screen.login => (
          'Welcome back',
          'Sign in with your email and password to view your groups.',
        ),
        Screen.register => (
          'Create your account',
          'Set up your Kharcha profile to start splitting bills with friends and roommates.',
        ),
        Screen.verify => (
          'Verify your email',
          'If eligible, check your inbox for a 15-minute code. Enter it with your registration password.',
        ),
        Screen.resend => (
          'Request a code',
          'Enter the email you registered with.',
        ),
        Screen.link => (
          'Link Google',
          'Enter your Kharcha password and select the same Google account again to confirm.',
        ),
        Screen.forgot => (
          'Reset your password',
          'Enter your registered email to receive a recovery code.',
        ),
        Screen.reset => (
          'Reset your password',
          'If the account exists, check your email for a code valid for 15 minutes.',
        ),
        _ => ('Kharcha', motto),
      };
      final splash = page == Screen.splash;
      return PopScope(
        canPop: !form && !auth.busy,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && form) auth.back();
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Align(
              alignment: splash ? Alignment.center : Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  key: ValueKey(page),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (splash) ...[
                        Center(child: logo(80)),
                        const SizedBox(height: 16),
                        const Text(
                          'Kharcha',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 56,
                            vertical: 12,
                          ),
                          child: Text(motto, textAlign: TextAlign.center),
                        ),
                        const Text(
                          'Calm group ledger',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: pine, fontSize: 12),
                        ),
                      ] else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 24,
                          ),
                          decoration: const BoxDecoration(
                            color: pine,
                            borderRadius: BorderRadius.vertical(
                              bottom: Radius.circular(14),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 16,
                            children: [
                              if (form)
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    IconButton.filled(
                                      tooltip: 'Back',
                                      onPressed: auth.busy ? null : auth.back,
                                      style: IconButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xff216b50,
                                        ),
                                      ),
                                      icon: const Icon(Icons.arrow_back),
                                    ),
                                    logo(40),
                                  ],
                                )
                              else
                                Row(
                                  children: [
                                    logo(56),
                                    const SizedBox(width: 12),
                                    const Text(
                                      'Kharcha',
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              Text(
                                form ? title : 'Shared expenses, settled without friction.',
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  color: Colors.white,
                                  fontSize: 28,
                                  height: 1.22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                form ? subtitle : motto,
                                style: const TextStyle(
                                  color: Color(0xffe8f3ec),
                                  height: 1.43,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 14,
                          children: [
                            if (auth.busy)
                              const LinearProgressIndicator(
                                semanticsLabel: 'Please wait',
                              ),
                            if (splash && auth.busy)
                              const Text(
                                'Connecting to Kharcha servers…',
                                textAlign: TextAlign.center,
                              ),
                            if (auth.message != null)
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  auth.message!,
                                  style: TextStyle(
                                    color: pine,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            if (splash && auth.message != null)
                              FilledButton.tonal(
                                onPressed: () => auth.submit(),
                                child: const Text('Retry'),
                              ),
                            if (page == Screen.welcome) ...[
                              for (final (icon, label, detail) in const [
                                (
                                  Icons.receipt_long,
                                  'Record once',
                                  'Log who paid and split equally across selected friends in seconds.',
                                ),
                                (
                                  Icons.calculate,
                                  'Calculate automatically',
                                  'See consolidated balances across all groups in one calm view.',
                                ),
                                (
                                  Icons.verified,
                                  'Settle transparently',
                                  'The payer reports payment. Only the receiver can confirm it.',
                                ),
                              ])
                                ListTile(
                                  tileColor: const Color(0xfff5f6f5),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: const Color(0xffe8f3ec),
                                    child: Icon(icon, color: pine),
                                  ),
                                  title: Text(label),
                                  subtitle: Text(detail),
                                ),
                              action(
                                'Create account',
                                () => auth.go(Screen.register),
                              ),
                              OutlinedButton(
                                onPressed: () => auth.go(Screen.login),
                                child: const Text('Sign in'),
                              ),
                            ],
                            if (form) Credentials(auth),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

Widget action(String label, VoidCallback? tap) => FilledButton.icon(
  style: FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(54),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  ),
  onPressed: tap,
  icon: const Icon(Icons.arrow_forward),
  iconAlignment: IconAlignment.end,
  label: Text(label),
);

class Credentials extends StatefulWidget {
  final AuthState auth;
  const Credentials(this.auth, {super.key});
  @override
  State<Credentials> createState() => _CredentialsState();
}

class _CredentialsState extends State<Credentials> {
  final form = GlobalKey<FormState>();
  final fields = <String, String>{};
  bool hidden = true;
  Widget field(String key, String label, {bool secret = false}) =>
      TextFormField(
        enabled: !widget.auth.busy,
        obscureText: secret && (hidden || key == 'token'),
        autocorrect: false,
        enableSuggestions: !secret,
        keyboardType: key == 'email'
            ? TextInputType.emailAddress
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          errorMaxLines: 3,
          suffixIcon: key == 'password'
              ? IconButton(
                  tooltip: hidden ? 'Show password' : 'Hide password',
                  onPressed: () => setState(() => hidden = !hidden),
                  icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                )
              : null,
        ),
        onChanged: (v) => fields[key] = secret ? v : v.trim(),
        validator: (_) {
          final value = fields[key] ?? '';
          if (value.trim().isEmpty) return 'Enter $label';
          if (key == 'email' &&
              (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value) ||
                  value.length > 254)) {
            return 'Enter a valid email address';
          }
          if (key == 'password' &&
              widget.auth.screen != Screen.login &&
              value.length < 12) {
            return 'Use at least 12 characters';
          }
          if (value.length >
              (key == 'email'
                  ? 254
                  : key == 'fullName'
                  ? 100
                  : 128)) {
            return 'Value is too long';
          }
          if (key == 'confirm' && value != fields['password']) {
            return 'Passwords must match';
          }
          return null;
        },
      );
  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    final page = auth.screen;
    final login = page == Screen.login,
        register = page == Screen.register,
        verify = page == Screen.verify,
        link = page == Screen.link,
        reset = page == Screen.reset;
    return Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (login || register)
            OutlinedButton(
              onPressed: auth.busy ? null : () => auth.submit({'google': true}),
              child: const Text('Continue with Google'),
            ),
          if (login)
            SegmentedButton<Screen>(
              segments: const [
                ButtonSegment(value: Screen.register, label: Text('Register')),
                ButtonSegment(value: Screen.login, label: Text('Sign in')),
              ],
              selected: {page},
              onSelectionChanged: (v) => auth.go(v.first),
            ),
          if (!verify && !link && page != Screen.resend)
            Text(
              register
                  ? 'Account Details'
                  : login
                  ? 'Account Sign In'
                  : reset
                  ? 'Step 2 · New Password'
                  : 'Step 1 · Verify Identity',
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: pine,
              ),
            ),
          if (register) field('fullName', 'Full Name'),
          if (!reset && !verify && !link) field('email', 'Email'),
          if (reset || verify)
            field(
              'token',
              verify ? 'Verification code' : 'Recovery code',
              secret: true,
            ),
          if (login || register || reset || verify || link)
            field(
              'password',
              reset ? 'New Password' : 'Password',
              secret: true,
            ),
          if (register || reset)
            field('confirm', 'Confirm Password', secret: true),
          if (login)
            TextButton(
              onPressed: () => auth.go(Screen.forgot),
              child: const Text('Forgot password?'),
            ),
          action(
            verify
                ? 'Verify email'
                : link
                ? 'Link Google account'
                : login
                ? 'Sign in'
                : register
                ? 'Create Account'
                : reset
                ? 'Update Password'
                : 'Send Code',
            auth.busy
                ? null
                : () {
                    if (form.currentState!.validate()) {
                      auth.submit({...fields}..remove('confirm'));
                    }
                  },
          ),
          if (login || link)
            TextButton(
              onPressed: () => auth.go(Screen.verify),
              child: const Text('Verify your email'),
            ),
          if (verify)
            TextButton(
              onPressed: () => auth.go(Screen.resend),
              child: const Text('Resend verification code'),
            ),
          if (verify || link)
            TextButton(
              onPressed: () => auth.go(Screen.forgot),
              child: const Text('Forgot password?'),
            ),
          if (register)
            TextButton(
              onPressed: () => auth.go(Screen.login),
              child: const Text('Already have an account? Sign in'),
            ),
          if (login || register)
            const Text(
              'No ads. No spam. Your ledger stays private to your groups.',
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }
}
