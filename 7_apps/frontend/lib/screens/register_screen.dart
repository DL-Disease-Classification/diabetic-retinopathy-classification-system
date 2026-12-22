import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final pass2Ctrl = TextEditingController();
  bool loading = false;
  bool hidePass = true;
  String? errorKey;

  @override
  void dispose() {
    for (final c in [nameCtrl, emailCtrl, passCtrl, pass2Ctrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      loading = true;
      errorKey = null;
    });
    try {
      await action();
      // Lets the phone / browser offer to save the new email and password
      TextInput.finishAutofillContext();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _register() {
    final name = nameCtrl.text.trim();
    final email = emailCtrl.text.trim();
    if (name.isEmpty || email.isEmpty || passCtrl.text.isEmpty) {
      setState(() => errorKey = 'fill_all');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => errorKey = 'invalid_email');
      return;
    }
    if (passCtrl.text.length < 6) {
      setState(() => errorKey = 'auth_err_weak');
      return;
    }
    if (passCtrl.text != pass2Ctrl.text) {
      setState(() => errorKey = 'passwords_no_match');
      return;
    }
    _run(() => AuthService.registerWithEmail(
        name: name, email: email, password: passCtrl.text));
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
              Text(s.t('create_account_title'),
                  style: const TextStyle(fontSize: AppText.display, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(s.t('create_account_sub'),
                  style: const TextStyle(fontSize: AppText.bodyLarge, color: AppColors.muted)),
              const SizedBox(height: 28),

              GoogleButton(
                label: s.t('continue_google'),
                onPressed: loading ? null : () => _run(AuthService.signInWithGoogle),
              ),
              const OrDivider(),

              AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
              FieldLabel(s.t('name')),
              TextField(
                controller: nameCtrl,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
              ),
              const SizedBox(height: 16),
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
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  suffixIcon: IconButton(
                    icon: Icon(hidePass ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => hidePass = !hidePass),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FieldLabel(s.t('confirm_password')),
              TextField(
                controller: pass2Ctrl,
                obscureText: hidePass,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.newPassword],
                onSubmitted: (_) => _register(),
              ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (errorKey != null) ...[
                ErrorBox(text: s.t(errorKey!)),
                const SizedBox(height: 12),
              ],
              LoadingButton(label: s.t('create_account'), loading: loading, onPressed: _register),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(s.t('have_account_login'), style: const TextStyle(color: AppColors.muted)),
                  TextButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const LoginScreen())),
                    child: Text(s.t('sign_in')),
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
