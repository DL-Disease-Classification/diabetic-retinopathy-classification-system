import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/common.dart';
import '../widgets/doctor_fields.dart';

class DoctorInfoScreen extends StatefulWidget {
  const DoctorInfoScreen({super.key});

  @override
  State<DoctorInfoScreen> createState() => _DoctorInfoScreenState();
}

class _DoctorInfoScreenState extends State<DoctorInfoScreen> {
  final specialtyCtrl = TextEditingController();
  final workplaceCtrl = TextEditingController();
  final licenseCtrl = TextEditingController();
  bool loading = false;
  String? errorKey;

  @override
  void dispose() {
    for (final c in [specialtyCtrl, workplaceCtrl, licenseCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (specialtyCtrl.text.trim().isEmpty ||
        workplaceCtrl.text.trim().isEmpty ||
        licenseCtrl.text.trim().isEmpty) {
      setState(() => errorKey = 'fill_all');
      return;
    }
    setState(() {
      loading = true;
      errorKey = null;
    });
    try {
      await AuthService.submitDoctor(
        specialty: specialtyCtrl.text,
        workplace: workplaceCtrl.text,
        licenseNo: licenseCtrl.text,
      );
      // AuthGate now shows PendingScreen underneath — close this form.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(alignment: AlignmentDirectional.centerStart, child: BackSquareButton()),
              const SizedBox(height: 28),
              Text(s.t('doctor_info_title'),
                  style: const TextStyle(fontSize: AppText.display, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(s.t('doctor_info_sub'),
                  style: const TextStyle(fontSize: AppText.bodyLarge, color: AppColors.muted)),
              const SizedBox(height: 28),
              FieldLabel(s.t('specialty')),
              SpecialtyPicker(controller: specialtyCtrl),
              const SizedBox(height: 16),
              FieldLabel(s.t('workplace')),
              WorkplaceField(controller: workplaceCtrl),
              const SizedBox(height: 16),
              FieldLabel(s.t('license_no')),
              TextField(controller: licenseCtrl, textDirection: TextDirection.ltr),
              const SizedBox(height: 24),
              if (errorKey != null) ...[
                ErrorBox(text: s.t(errorKey!)),
                const SizedBox(height: 12),
              ],
              LoadingButton(label: s.t('submit'), loading: loading, onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}
