import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/common.dart';

/// For patients whose doctor created a file for them at the clinic.
/// They type the invite code + their phone number, and they're in:
/// no email, no password.
class InviteLoginScreen extends StatefulWidget {
  const InviteLoginScreen({super.key});

  @override
  State<InviteLoginScreen> createState() => _InviteLoginScreenState();
}

class _InviteLoginScreenState extends State<InviteLoginScreen> {
  final codeCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  bool loading = false;
  String? errorKey;

  @override
  void dispose() {
    codeCtrl.dispose();
    phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _enter() async {
    final s = S.of(context);
    if (codeCtrl.text.trim().isEmpty) {
      setState(() => errorKey = 'required_field');
      return;
    }
    if (!LinkService.isValidPhone(phoneCtrl.text)) {
      setState(() => errorKey = 'phone_invalid');
      return;
    }
    setState(() {
      loading = true;
      errorKey = null;
    });
    try {
      final r = await AuthService.signInWithInvite(codeCtrl.text, phoneCtrl.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      // AuthGate (the root) is already showing the patient app underneath.
      Navigator.of(context).popUntil((route) => route.isFirst);
      messenger.showSnackBar(SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(s
            .t('invite_welcome')
            .replaceAll('{name}', r.name)
            .replaceAll('{doctor}', r.doctorName)),
      ));
    } on LinkException catch (e) {
      if (mounted) setState(() => errorKey = e.key);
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
            const Align(alignment: AlignmentDirectional.centerStart, child: BackSquareButton()),
            const SizedBox(height: 24),
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.vpn_key_outlined, size: 30, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(s.t('have_invite'),
                style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(s.t('invite_login_sub'),
                style: const TextStyle(fontSize: AppText.bodyLarge, height: 1.45, color: AppColors.muted)),
            const SizedBox(height: 28),
            FieldLabel(s.t('enter_invite')),
            TextField(
              controller: codeCtrl,
              textCapitalization: TextCapitalization.characters,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: AppText.title, letterSpacing: 2, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(hintText: 'I-XXXXXX'),
            ),
            const SizedBox(height: 18),
            FieldLabel(s.t('your_phone')),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: AppText.title, letterSpacing: 1),
              decoration: const InputDecoration(hintText: '05XXXXXXXX'),
              onSubmitted: (_) => _enter(),
            ),
            const SizedBox(height: 8),
            Text(s.t('your_phone_hint'),
                style: const TextStyle(fontSize: AppText.body, color: AppColors.muted)),
            if (errorKey != null) ...[
              const SizedBox(height: 16),
              ErrorBox(text: s.t(errorKey!)),
            ],
            const SizedBox(height: 28),
            LoadingButton(label: s.t('enter'), loading: loading, onPressed: _enter),
          ],
        ),
      ),
    );
  }
}
