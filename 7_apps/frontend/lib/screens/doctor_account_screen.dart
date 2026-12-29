import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/account_widgets.dart';
import '../widgets/common.dart';
import '../widgets/doctor_fields.dart';
import 'doctor_home_screen.dart' show CopyableCode;

/// The doctor's "My account" page: details, password, language, log out.
class DoctorAccountScreen extends StatelessWidget {
  const DoctorAccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = AuthService.currentUser!.uid;
    return Scaffold(
      body: ListenableBuilder(
        // Redraws when the language changes
        listenable: AppState.instance,
        builder: (context, _) => StreamBuilder(
          stream: AuthService.userDoc(uid).snapshots(),
          builder: (context, snap) {
            final d = snap.data?.data() ?? const <String, dynamic>{};
            return _Body(data: d, loading: !snap.hasData);
          },
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool loading;
  const _Body({required this.data, required this.loading});

  String _v(String key) => (data[key] as String?)?.trim() ?? '';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final name = _v('name').isEmpty ? AppState.instance.userName : _v('name');
    final email = AuthService.currentUser?.email ?? _v('email');
    final verified = data['verified'] == true;

    return SafeArea(
      top: false, // the colored header runs under the status bar
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          HeaderBand(
            child: Row(
              children: [
                SquareIconButton(
                  icon: Icons.arrow_back_ios_new,
                  tooltip: s.t('back'),
                  mirror: true,
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(s.t('profile'),
                      style: const TextStyle(
                          fontSize: AppText.display,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Name, email, status
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppTheme.card(),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.primarySoft,
                        child: Icon(Icons.medical_services_outlined,
                            color: AppColors.primary, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                style: const TextStyle(
                                    fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                            if (email.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(email,
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                      fontSize: AppText.small, color: AppColors.muted)),
                            ],
                            const SizedBox(height: 8),
                            _StatusChip(verified: verified),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // The code patients use to send this doctor a request
                if (verified && _v('doctorCode').isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: AppTheme.card(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(s.t('doctor_code_title'),
                            style: const TextStyle(
                                fontSize: AppText.body, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(s.t('doctor_code_sub'),
                            style: const TextStyle(
                                fontSize: AppText.small, color: AppColors.muted)),
                        const SizedBox(height: 10),
                        CopyableCode(code: _v('doctorCode')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                const SizedBox(height: 16),

                // Work details
                _SectionTitle(s.t('account_info')),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  decoration: AppTheme.card(),
                  child: Column(
                    children: [
                      _InfoRow(
                          icon: Icons.local_hospital_outlined,
                          label: s.t('specialty'),
                          value: _v('specialty')),
                      const Divider(height: 1, color: AppColors.border),
                      _InfoRow(
                          icon: Icons.apartment_outlined,
                          label: s.t('workplace'),
                          value: _v('workplace')),
                      const Divider(height: 1, color: AppColors.border),
                      _InfoRow(
                        icon: Icons.badge_outlined,
                        label: s.t('license_no'),
                        value: _v('licenseNo'),
                        ltr: true,
                        locked: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(s.t('license_locked'),
                    style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: loading
                      ? null
                      : () => showDialog<void>(
                            context: context,
                            builder: (_) => _EditInfoDialog(
                              name: name,
                              specialty: _v('specialty'),
                              workplace: _v('workplace'),
                            ),
                          ),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  label: Text(s.t('edit_info')),
                ),
                const SizedBox(height: 24),

                // Password
                _SectionTitle(s.t('security')),
                TileCard(children: [
                  if (AuthService.hasPassword)
                    ListTile(
                      leading: const Icon(Icons.lock_outline, color: AppColors.primary),
                      title: Text(s.t('change_password')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showDialog<void>(
                          context: context, builder: (_) => const ChangePasswordDialog()),
                    )
                  else
                    ListTile(
                      leading: const Icon(Icons.info_outline, color: AppColors.muted),
                      title: Text(s.t('google_no_password'),
                          style: const TextStyle(fontSize: AppText.small)),
                    ),
                ]),
                const SizedBox(height: 24),

                const LanguageSwitch(),
                const SizedBox(height: 24),

                TileCard(children: [
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(s.t('about')),
                    onTap: () => showAboutDialog(
                      context: context,
                      applicationName: s.t('app_name'),
                      applicationVersion: '1.0.0',
                      children: [Text(s.t('disclaimer_long'))],
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout, color: AppColors.danger),
                    title: Text(s.t('logout'),
                        style: const TextStyle(color: AppColors.danger)),
                    onTap: () async {
                      if (!await askSignOut(context)) return;
                      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                      // AuthGate notices the sign-out and shows the Welcome screen
                      await AuthService.signOut();
                    },
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: AppText.body, fontWeight: FontWeight.w600, color: AppColors.muted)),
      );
}

class _StatusChip extends StatelessWidget {
  final bool verified;
  const _StatusChip({required this.verified});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = verified ? AppColors.success : const Color(0xFF8A5300);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: verified ? const Color(0xFFE3F4EA) : const Color(0xFFFFF1DC),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(verified ? Icons.verified_outlined : Icons.hourglass_top, size: 16, color: color),
          const SizedBox(width: 6),
          Text(s.t(verified ? 'doctor_verified' : 'doctor_pending'),
              style: TextStyle(
                  fontSize: AppText.small, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool ltr;
  final bool locked;
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.ltr = false,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                const SizedBox(height: 2),
                Text(value.isEmpty ? '—' : value,
                    textDirection: ltr ? TextDirection.ltr : null,
                    style: const TextStyle(
                        fontSize: AppText.body, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          if (locked) const Icon(Icons.lock_outline, size: 18, color: AppColors.muted),
        ],
      ),
    );
  }
}

/// Edit name, specialty and workplace (not the license number).
class _EditInfoDialog extends StatefulWidget {
  final String name;
  final String specialty;
  final String workplace;
  const _EditInfoDialog(
      {required this.name, required this.specialty, required this.workplace});

  @override
  State<_EditInfoDialog> createState() => _EditInfoDialogState();
}

class _EditInfoDialogState extends State<_EditInfoDialog> {
  late final nameCtrl = TextEditingController(text: widget.name);
  late final specialtyCtrl = TextEditingController(text: widget.specialty);
  late final workplaceCtrl = TextEditingController(text: widget.workplace);
  bool saving = false;
  String? errorKey;

  @override
  void dispose() {
    for (final c in [nameCtrl, specialtyCtrl, workplaceCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if ([nameCtrl, specialtyCtrl, workplaceCtrl].any((c) => c.text.trim().isEmpty)) {
      setState(() => errorKey = 'fill_all');
      return;
    }
    setState(() {
      saving = true;
      errorKey = null;
    });
    try {
      await AuthService.updateDoctorProfile(
        name: nameCtrl.text,
        specialty: specialtyCtrl.text,
        workplace: workplaceCtrl.text,
      );
      AppState.instance.userName = nameCtrl.text.trim();
      AppState.instance.refresh();
      if (!mounted) return;
      final s = S.of(context);
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(s.t('info_saved'))));
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.t('edit_info')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
                controller: nameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: s.t('name'))),
            const SizedBox(height: 12),
            SpecialtyPicker(controller: specialtyCtrl, label: s.t('specialty')),
            const SizedBox(height: 12),
            WorkplaceField(controller: workplaceCtrl, label: s.t('workplace')),
            if (errorKey != null) ...[
              const SizedBox(height: 10),
              Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: saving ? null : () => Navigator.of(context).pop(),
            child: Text(s.t('cancel'))),
        TextButton(
          onPressed: saving ? null : _save,
          child: saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
              : Text(s.t('save')),
        ),
      ],
    );
  }
}
