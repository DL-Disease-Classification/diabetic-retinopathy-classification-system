import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/common.dart';

/// For guest accounts (entered with an invite code): add Google or an
/// email + password to the SAME account, so it isn't lost when the phone
/// changes or the app is deleted. All scans and messages stay as they are.
class ProtectAccountScreen extends StatefulWidget {
  const ProtectAccountScreen({super.key});

  @override
  State<ProtectAccountScreen> createState() => _ProtectAccountScreenState();
}

class _ProtectAccountScreenState extends State<ProtectAccountScreen> {
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool loading = false;
  String? errorKey;

  @override
  void dispose() {
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    final s = S.of(context);
    setState(() {
      loading = true;
      errorKey = null;
    });
    try {
      await action();
      AppState.instance.refresh(); // hides the "protect your account" card
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('protect_done'))));
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            Row(
              children: [
                const BackSquareButton(),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(s.t('protect_title'),
                      style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFF8A5300)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.t('protect_warn_title'),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, color: Color(0xFF8A5300))),
                        const SizedBox(height: 4),
                        Text(s.t('protect_warn'),
                            style: const TextStyle(fontSize: AppText.body, height: 1.45)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(s.t('protect_body'),
                style: const TextStyle(fontSize: AppText.bodyLarge, height: 1.5, color: AppColors.muted)),
            const SizedBox(height: 24),
            GoogleButton(
              label: s.t('protect_google'),
              onPressed: loading ? null : () => _run(AuthService.protectWithGoogle),
            ),
            const SizedBox(height: 16),
            const OrDivider(),
            const SizedBox(height: 16),
            FieldLabel(s.t('email')),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
            ),
            const SizedBox(height: 14),
            FieldLabel(s.t('password')),
            TextField(
              controller: passCtrl,
              obscureText: true,
              textDirection: TextDirection.ltr,
            ),
            if (errorKey != null) ...[
              const SizedBox(height: 16),
              ErrorBox(text: s.t(errorKey!)),
            ],
            const SizedBox(height: 24),
            LoadingButton(
              label: s.t('protect_email'),
              loading: loading,
              onPressed: () {
                if (emailCtrl.text.trim().isEmpty || passCtrl.text.isEmpty) {
                  setState(() => errorKey = 'required_field');
                  return;
                }
                _run(() => AuthService.protectWithEmail(emailCtrl.text, passCtrl.text));
              },
            ),
          ],
        ),
      ),
    );
  }
}
