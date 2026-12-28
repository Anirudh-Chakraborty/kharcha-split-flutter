import 'package:material_ui/material_ui.dart';

import 'state.dart';

const pine = Color(0xff123d34);
const motto = 'Record once. Calculate automatically. Settle transparently.';
Widget logo(double size) => ClipRRect(
  borderRadius: BorderRadius.circular(size / 5),
  child: Image.asset(
    'assets/logo.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
  ),
);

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
        Screen.account => (
          'Hello, ${auth.name}',
          'You’re signed in to Kharcha.',
        ),
        _ => ('Kharcha', 'Hisab Kitab'),
      };
      final splash = page == Screen.splash;
      return PopScope(
        canPop: !form && !auth.busy,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && form) auth.back();
        },
        child: Scaffold(
          backgroundColor: splash ? pine : null,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  key: ValueKey(page),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 24,
                        ),
                        decoration: const BoxDecoration(
                          color: pine,
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(24),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: form
                              ? CrossAxisAlignment.start
                              : CrossAxisAlignment.center,
                          spacing: 12,
                          children: [
                            if (form)
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  IconButton.filled(
                                    tooltip: 'Back',
                                    onPressed: auth.busy ? null : auth.back,
                                    icon: const Icon(Icons.arrow_back),
                                  ),
                                  logo(40),
                                ],
                              )
                            else
                              logo(splash ? 112 : 64),
                            Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              splash ? motto : subtitle,
                              textAlign: form
                                  ? TextAlign.start
                                  : TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xffe8f3ec),
                                fontSize: 16,
                              ),
                            ),
                            if (splash)
                              const Text(
                                'Calm group ledger',
                                style: TextStyle(color: Colors.white70),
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
                            if (auth.message != null)
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  auth.message!,
                                  style: TextStyle(
                                    color: splash ? Colors.white : pine,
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
                              const Text(
                                'Shared expenses, settled without friction.',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: pine,
                                ),
                              ),
                              const Text(motto),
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
                                  'Both payer and receiver confirm every settlement before it clears.',
                                ),
                              ])
                                ListTile(
                                  tileColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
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
                            if (page == Screen.account) ...[
                              action(
                                'Sign out',
                                auth.busy ? null : () => auth.submit(),
                              ),
                              if (auth.message != null)
                                TextButton(
                                  onPressed: () => auth.submit({'check': true}),
                                  child: const Text('Retry'),
                                ),
                            ],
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
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
