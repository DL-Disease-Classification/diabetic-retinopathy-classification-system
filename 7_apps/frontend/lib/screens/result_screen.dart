import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../services/scan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'private_notes_section.dart';
import 'review_screen.dart';

/// Shows a saved scan.
///
/// [patient] == null  -> patient viewing their own scan
/// [patient] != null  -> doctor viewing a patient's scan (can edit / delete)
class ResultScreen extends StatelessWidget {
  final ScanResult result;
  final PatientLink? patient;
  const ResultScreen({super.key, required this.result, this.patient});

  bool get isDoctor => patient != null;

  /// A doctor can change only the scans they made (older scans with no
  /// doctor saved stay editable). The Firestore rules check the same thing.
  bool get canEdit =>
      isDoctor && (result.doctorId == null || result.doctorId == AuthService.currentUser?.uid);

  Future<void> _edit(BuildContext context) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ReviewScreen(patient: patient!, scan: result, existing: true),
    ));
    // Go back to the patient's page, which shows the updated scan.
    if (changed == true && context.mounted) Navigator.of(context).pop();
  }

  Future<void> _delete(BuildContext context) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.t('delete_scan')),
        content: Text(s.t('delete_scan_body')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.t('cancel'))),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(s.t('delete')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await ScanService.delete(patient!.patientId, result.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);

    void soon() => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.t('coming_soon'))));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                children: [
                  Row(
                    children: [
                      const BackSquareButton(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(s.t('scan_result'),
                            style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
                      ),
                      if (canEdit)
                        SquareIconButton(
                          icon: Icons.delete_outline,
                          tooltip: s.t('delete_scan'),
                          onTap: () => _delete(context),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (isDoctor) ...[
                    PatientBanner(name: patient!.name),
                    const SizedBox(height: 16),
                  ],
                  ResultCard(result: result),
                  if (result.corrected) ...[
                    const SizedBox(height: 10),
                    CorrectedNote(aiGrade: result.aiGrade),
                  ],
                  const SizedBox(height: 14),
                  AdviceCard(grade: result.grade),
                  if ((result.note ?? '').isNotEmpty) ...[
                    const SizedBox(height: 14),
                    DoctorNoteCard(note: result.note!, doctorName: result.doctorName),
                  ],
                  // Doctor's own notes on this scan (any linked doctor, only they see them)
                  if (isDoctor && result.id.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    PrivateNotesSection(patientId: patient!.patientId, scanId: result.id),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                children: [
                  if (canEdit) ...[
                    OutlinedButton.icon(
                      onPressed: () => _edit(context),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(s.t('edit')),
                    ),
                    const SizedBox(height: 10),
                  ],
                  ElevatedButton.icon(
                    onPressed: soon,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text(s.t('download_pdf')),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.t('disclaimer_long'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Image, eye, date, grade, severity scale, confidence and quality.
class ResultCard extends StatelessWidget {
  final ScanResult result;
  const ResultCard({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final sev = result.severity;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.card(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Made-up grade: say so, so nobody takes it for a real one
          if (result.isDemo) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1DC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.science_outlined, size: 18, color: Color(0xFF8A5300)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(s.t('demo_result'),
                        style: const TextStyle(
                            fontSize: AppText.small,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF8A5300))),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              FundusAvatar(size: 64, imagePath: result.imagePath),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.t(result.eye == Eye.left ? 'left_eye' : 'right_eye')} · '
                      '${formatDate(result.date, s.isArabic)}',
                      style: const TextStyle(fontSize: AppText.small, color: AppColors.muted),
                    ),
                    const SizedBox(height: 4),
                    Text(s.t(sev.labelKey),
                        style: TextStyle(
                            fontSize: AppText.headline, fontWeight: FontWeight.w700, color: sev.ink)),
                    Text(
                      s.t('grade_of').replaceAll('{g}', '${result.grade}'),
                      style: const TextStyle(fontSize: AppText.body, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SeverityBar(grade: result.grade, showNumbers: true),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(s.t('scale_start'),
                    style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
              ),
              Text(s.t('scale_end'),
                  style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Stat(
                label: s.t('model_confidence'),
                value: '${(result.confidence * 100).round()}%',
              ),
              const SizedBox(width: 10),
              _Stat(
                label: s.t('image_quality'),
                value: s.t('quality_${result.quality}'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "What to do now" box, colored by grade.
class AdviceCard extends StatelessWidget {
  final int grade;
  const AdviceCard({super.key, required this.grade});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final sev = Severity.of(grade);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: sev.soft, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: sev.ink, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('next_steps'),
                    style: TextStyle(
                        fontSize: AppText.body, fontWeight: FontWeight.w700, color: sev.ink)),
                const SizedBox(height: 4),
                Text(s.t(sev.adviceKey),
                    style: const TextStyle(
                        fontSize: AppText.body, height: 1.45, color: Color(0xFF2E3F4B))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Grade set by the doctor (AI estimate: 3)"
class CorrectedNote extends StatelessWidget {
  final int aiGrade;
  const CorrectedNote({super.key, required this.aiGrade});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Row(
      children: [
        const Icon(Icons.verified_user_outlined, size: 18, color: AppColors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            s.t('corrected_by_doctor').replaceAll('{g}', '$aiGrade'),
            style: const TextStyle(fontSize: AppText.body, color: AppColors.primaryDark),
          ),
        ),
      ],
    );
  }
}

class DoctorNoteCard extends StatelessWidget {
  final String note;
  final String? doctorName;
  const DoctorNoteCard({super.key, required this.note, this.doctorName});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sticky_note_2_outlined, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(s.t('doctor_note'),
                  style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          Text(note, style: const TextStyle(fontSize: AppText.body, height: 1.5)),
          if ((doctorName ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(s.t('by_doctor').replaceAll('{name}', doctorName!),
                style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
