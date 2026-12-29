import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_widgets.dart';
import 'doctor_info_screen.dart';

/// Shown once, right after the first sign-in.
class RoleSelectScreen extends StatefulWidget {
  const RoleSelectScreen({super.key});

  @override
  State<RoleSelectScreen> createState() => _RoleSelectScreenState();
}

class _RoleSelectScreenState extends State<RoleSelectScreen> {
  String role = 'patient';
  bool loading = false;
  String? errorKey;

  Future<void> _continue() async {
    if (role == 'doctor') {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const DoctorInfoScreen()));
      return;
    }
    setState(() {
      loading = true;
      errorKey = null;
    });
    try {
      await AuthService.choosePatient(); // AuthGate switches to the patient app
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.t('role_title'),
                  style: const TextStyle(fontSize: AppText.display, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(s.t('role_sub'),
                  style: const TextStyle(fontSize: AppText.bodyLarge, color: AppColors.muted)),
              const SizedBox(height: 28),
              _RoleCard(
                icon: Icons.favorite_outline,
                title: s.t('role_patient'),
                subtitle: s.t('role_patient_sub'),
                selected: role == 'patient',
                onTap: () => setState(() => role = 'patient'),
              ),
              const SizedBox(height: 12),
              _RoleCard(
                icon: Icons.medical_services_outlined,
                title: s.t('role_doctor'),
                subtitle: s.t('role_doctor_sub'),
                selected: role == 'doctor',
                onTap: () => setState(() => role = 'doctor'),
              ),
              const Spacer(),
              if (errorKey != null) ...[
                ErrorBox(text: s.t(errorKey!)),
                const SizedBox(height: 12),
              ],
              LoadingButton(label: s.t('continue'), loading: loading, onPressed: _continue),
              TextButton(onPressed: AuthService.signOut, child: Text(s.t('logout'))),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: selected ? Colors.white : AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: const TextStyle(fontSize: AppText.body, color: AppColors.muted)),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppColors.primary : AppColors.inputBorder,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
