import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';
import '../widgets/app_frame.dart';
import '../widgets/auth_layout.dart';
import 'invite_login_screen.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// First page: create an account, sign in, or enter with an invite code.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);

    void open(Widget page) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

    final actions = <Widget>[
      ElevatedButton(
          onPressed: () => open(const RegisterScreen()), child: Text(s.t('create_account'))),
      const SizedBox(height: 12),
      OutlinedButton(onPressed: () => open(const LoginScreen()), child: Text(s.t('sign_in'))),
      const SizedBox(height: 20),
      // Patient whose doctor made them a file: code + phone, no email
      _InviteCard(onTap: () => open(const InviteLoginScreen())),
      const SizedBox(height: 20),
      Text(
        s.t('disclaimer_short'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted),
      ),
    ];

    // Computer: the drawing and the description are on the other side
    if (FrameInfo.brandPanelOf(context)) {
      return AuthPage(
        showBack: false,
        children: [
          AuthTitle(title: s.t('welcome_hi'), subtitle: s.t('welcome_choose')),
          ...actions,
        ],
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light, // white status icons over the teal
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              const AuthHero(),
              SafeArea(
                top: false,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 488),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.t('welcome_title'),
                          style: const TextStyle(
                              fontSize: AppText.display, height: 1.25, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.t('welcome_body'),
                          style: const TextStyle(
                              fontSize: AppText.bodyLarge, height: 1.45, color: AppColors.muted),
                        ),
                        const SizedBox(height: 24),
                        ...actions,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  final VoidCallback onTap;
  const _InviteCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Material(
      color: AppColors.primarySoft,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.vpn_key_outlined, color: AppColors.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.t('have_invite'),
                        style: const TextStyle(
                            fontSize: AppText.body, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(s.t('have_invite_sub'),
                        style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Flips by itself in Arabic
              const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
