import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/account_widgets.dart';
import '../widgets/doctor_fields.dart';

/// Doctor signed up but the admin hasn't approved them yet, or rejected them.
/// AuthGate listens to Firestore, so this screen changes by itself the
/// moment the admin decides.
class PendingScreen extends StatelessWidget {
  final bool rejected;
  final String reason;
  final String licenseNo;
  final String specialty;
  final String workplace;
  const PendingScreen({
    super.key,
    this.rejected = false,
    this.reason = '',
    this.licenseNo = '',
    this.specialty = '',
    this.workplace = '',
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = rejected ? AppColors.danger : AppColors.primary;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: rejected ? const Color(0xFFFDECEC) : AppColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(rejected ? Icons.error_outline : Icons.hourglass_top_rounded,
                      size: 44, color: color),
                ),
              ),
              const SizedBox(height: 28),
              Text(s.t(rejected ? 'rejected_title' : 'pending_title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Text(s.t(rejected ? 'rejected_body' : 'pending_body'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: AppText.bodyLarge, height: 1.5, color: AppColors.muted)),
              if (rejected && reason.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDECEC),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text('${s.t('admin_reason')}: $reason',
                      style: const TextStyle(color: AppColors.danger, height: 1.4)),
                ),
              ],
              const Spacer(),
              if (rejected) ...[
                FilledButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _ResubmitDialog(
                        licenseNo: licenseNo, specialty: specialty, workplace: workplace),
                  ),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                  child: Text(s.t('resubmit')),
                ),
                const SizedBox(height: 10),
              ],
              OutlinedButton(
                onPressed: () async {
                  if (await askSignOut(context)) await AuthService.signOut();
                },
                child: Text(s.t('logout')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fix the details and send them for review again.
class _ResubmitDialog extends StatefulWidget {
  final String licenseNo;
  final String specialty;
  final String workplace;
  const _ResubmitDialog(
      {required this.licenseNo, required this.specialty, required this.workplace});

  @override
  State<_ResubmitDialog> createState() => _ResubmitDialogState();
}

class _ResubmitDialogState extends State<_ResubmitDialog> {
  late final licenseCtrl = TextEditingController(text: widget.licenseNo);
  late final specialtyCtrl = TextEditingController(text: widget.specialty);
  late final workplaceCtrl = TextEditingController(text: widget.workplace);
  bool busy = false;
  String? errorKey;

  @override
  void dispose() {
    for (final c in [licenseCtrl, specialtyCtrl, workplaceCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    if ([licenseCtrl, specialtyCtrl, workplaceCtrl].any((c) => c.text.trim().isEmpty)) {
      setState(() => errorKey = 'fill_all');
      return;
    }
    setState(() {
      busy = true;
      errorKey = null;
    });
    try {
      await AuthService.resubmitDoctor(
        licenseNo: licenseCtrl.text,
        specialty: specialtyCtrl.text,
        workplace: workplaceCtrl.text,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.t('resubmit')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
                controller: licenseCtrl,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: s.t('license_no'))),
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
            onPressed: busy ? null : () => Navigator.of(context).pop(), child: Text(s.t('cancel'))),
        FilledButton(
          onPressed: busy ? null : _send,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: Text(s.t('send_request')),
        ),
      ],
    );
  }
}
