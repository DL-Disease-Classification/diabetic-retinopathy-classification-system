import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'invite_login_screen.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final state = AppState.instance;

    void goLogin() =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
    void goRegister() =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen()));

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.visibility_outlined, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 8),
                  Text(s.t('app_name'),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppText.subtitle)),
                  const Spacer(),
                  // Quick language switch
                  TextButton(
                    onPressed: () => state.setLocale(
                        state.isArabic ? const Locale('en') : const Locale('ar')),
                    child: Text(state.isArabic ? 'English' : 'العربية'),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: Container(
                    width: 236,
                    height: 236,
                    decoration: const BoxDecoration(
                      color: AppColors.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const FundusIllustration(size: 180),
                  ),
                ),
              ),
              Text(
                s.t('welcome_title'),
                style: const TextStyle(fontSize: AppText.display, height: 1.2, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Text(
                s.t('welcome_body'),
                style: const TextStyle(fontSize: AppText.bodyLarge, height: 1.45, color: AppColors.muted),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _Feature(icon: Icons.remove_red_eye_outlined, label: s.t('feat_capture')),
                  const SizedBox(width: 8),
                  _Feature(icon: Icons.monitor_heart_outlined, label: s.t('feat_grade')),
                  const SizedBox(width: 8),
                  _Feature(icon: Icons.medical_services_outlined, label: s.t('feat_report')),
                ],
              ),
              const SizedBox(height: 24),
              ElevatedButton(onPressed: goRegister, child: Text(s.t('get_started'))),
              const SizedBox(height: 4),
              TextButton(onPressed: goLogin, child: Text(s.t('have_account'))),
              // Patient whose doctor made them a file: code + phone, no email
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const InviteLoginScreen())),
                icon: const Icon(Icons.vpn_key_outlined, size: 18),
                label: Text(s.t('have_invite')),
              ),
              Text(
                s.t('disclaimer_short'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Feature({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: AppTheme.card(radius: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.primary, size: 20),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: AppText.small, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
