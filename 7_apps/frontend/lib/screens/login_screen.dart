import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/common.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool loading = false;
  bool hidePass = true;
  bool remember = false; // web only: off = log out when the browser closes
  String? errorKey;

  @override
  void dispose() {
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  /// Runs an auth action with a spinner + error message.
  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      loading = true;
      errorKey = null;
    });
    try {
      await AuthService.setRemember(remember);
      await action();
      // Lets the phone / browser offer to save the email and password
      TextInput.finishAutofillContext();
      // AuthGate (the root) now shows the right screen — close login.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _emailLogin() {
    if (emailCtrl.text.trim().isEmpty || passCtrl.text.isEmpty) {
      setState(() => errorKey = 'fill_all');
      return;
    }
    _run(() => AuthService.signInWithEmail(emailCtrl.text, passCtrl.text));
  }

  Future<void> _forgot() async {
    final s = S.of(context);
    final email = emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => errorKey = 'enter_email_first');
      return;
    }
    try {
      await AuthService.sendPasswordReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('reset_sent'))));
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(alignment: AlignmentDirectional.centerStart, child: BackSquareButton()),
              const SizedBox(height: 28),
              Text(s.t('welcome_back'),
                  style: const TextStyle(fontSize: AppText.display, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(s.t('sign_in_sub'),
                  style: const TextStyle(fontSize: AppText.bodyLarge, color: AppColors.muted)),
              const SizedBox(height: 28),

              // Google first — the easiest option for most users
              GoogleButton(
                label: s.t('continue_google'),
                onPressed: loading ? null : () => _run(AuthService.signInWithGoogle),
              ),
              const OrDivider(),

              // The phone's / browser's password manager can fill these in
              AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FieldLabel(s.t('email')),
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      autofillHints: const [AutofillHints.email, AutofillHints.username],
                      decoration: const InputDecoration(hintText: 'name@example.com'),
                    ),
                    const SizedBox(height: 16),
                    FieldLabel(s.t('password')),
                    TextField(
                      controller: passCtrl,
                      obscureText: hidePass,
                      textDirection: TextDirection.ltr,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _emailLogin(),
                      decoration: InputDecoration(
                        hintText: '••••••••',
                        suffixIcon: IconButton(
                          icon: Icon(
                              hidePass ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => hidePass = !hidePass),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (kIsWeb)
                CheckboxListTile(
                  value: remember,
                  onChanged: loading ? null : (v) => setState(() => remember = v ?? false),
                  title: Text(s.t('remember_me')),
                  subtitle: Text(s.t('remember_me_hint'),
                      style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: loading ? null : _forgot, child: Text(s.t('forgot_password'))),
              ),

              if (errorKey != null) ErrorBox(text: s.t(errorKey!)),
              const SizedBox(height: 12),

              LoadingButton(label: s.t('sign_in'), loading: loading, onPressed: _emailLogin),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(s.t('new_here'), style: const TextStyle(color: AppColors.muted)),
                  TextButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const RegisterScreen())),
                    child: Text(s.t('create_account')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
