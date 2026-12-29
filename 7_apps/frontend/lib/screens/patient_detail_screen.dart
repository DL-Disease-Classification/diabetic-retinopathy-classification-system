import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../services/scan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/appointment_widgets.dart';
import '../widgets/common.dart';
import '../widgets/health_widgets.dart';
import '../widgets/medicine_widgets.dart';
import 'capture_screen.dart';
import 'doctor_home_screen.dart';
import '../widgets/glucose_widgets.dart';
import 'glucose_screen.dart';
import 'messages_screen.dart';
import 'private_notes_section.dart';
import 'team_notes_section.dart';
import 'result_screen.dart';

/// Doctor's view of one patient: invite code (if no account yet) + examinations.
/// Follows the link live, so the patient's privacy choices apply right away.
class PatientDetailScreen extends StatelessWidget {
  final PatientLink link;
  const PatientDetailScreen({super.key, required this.link});

  Future<void> _remove(BuildContext context, PatientLink link) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => RemovePatientDialog(link: link),
    );
    if (ok != true || !context.mounted) return;
    // Asked a second time: a wrong tap here is hard or impossible to undo
    final sure = await showDialog<bool>(
      context: context,
      builder: (_) => _LastWarningDialog(link: link),
    );
    if (sure != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(); // back to the list right away
    try {
      await LinkService.removePatient(link);
      messenger.showSnackBar(
          SnackBar(content: Text(s.t('patient_removed').replaceAll('{name}', link.name))));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('auth_err_generic'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PatientLink?>(
      stream: LinkService.watchLink(link.patientId),
      builder: (context, snap) {
        // Removed while the page was open
        if (snap.hasData && snap.data == null) {
          return _Notice(name: link.name, icon: Icons.link_off_rounded,
              titleKey: 'unlinked_title', bodyKey: 'unlinked_body');
        }
        final live = snap.data ?? link;
        // The patient paused sharing with this doctor
        if (live.paused) {
          return _Notice(name: live.name, icon: Icons.pause_circle_outline,
              titleKey: 'sharing_paused_title', bodyKey: 'sharing_paused_body');
        }
        return _page(context, live);
      },
    );
  }

  Widget _page(BuildContext context, PatientLink link) {
    final s = S.of(context);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        // The scan starts from this patient's page, so it's tied to them from the start.
        onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => CaptureScreen(patient: link))),
        icon: const Icon(Icons.center_focus_strong_outlined),
        label: Text(s.t('new_scan')),
      ),
      body: SafeArea(
        top: false, // the colored header runs under the status bar
        child: ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            HeaderBand(
              child: Row(
              children: [
                const BackSquareButton(),
                const SizedBox(width: 12),
                // Same avatar as on the list: it flies here (Hero)
                PatientAvatar(patientId: link.patientId, name: link.name),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(link.name,
                      style: const TextStyle(
                          fontSize: AppText.title, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
                SquareIconButton(
                  icon: Icons.person_remove_outlined,
                  tooltip: s.t('remove_patient'),
                  onTap: () => _remove(context, link),
                ),
              ],
            ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      MessagesScreen(patientId: link.patientId, patientName: link.name))),
              icon: const Icon(Icons.mail_outline, size: 18),
              label: Text(s.t('my_messages')),
            ),
            const SizedBox(height: 16),
            // Appointments this doctor set for the patient
            AppointmentsSection(patientId: link.patientId),
            const SizedBox(height: 16),
            // Patient's own log: sugar, pressure, HbA1c (read-only)
            if (link.shareGlucose) ...[
              GlucoseSummaryCard(
                patientId: link.patientId,
                onOpen: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) =>
                        GlucoseScreen(patientId: link.patientId, patientName: link.name))),
              ),
              const SizedBox(height: 10),
              HealthTiles(patientId: link.patientId, patientName: link.name),
            ] else
              const _HiddenNote(textKey: 'glucose_not_shared', icon: Icons.water_drop_outlined),
            const SizedBox(height: 10),
            // Always shown: a doctor must know them before prescribing
            PatientMedicinesCard(patientId: link.patientId),
            const SizedBox(height: 16),
            // Shared by all of this patient's doctors (not shown to the patient)
            TeamNotesSection(patientId: link.patientId),
            const SizedBox(height: 16),
            // Only this doctor sees these
            PrivateNotesSection(patientId: link.patientId),
            const SizedBox(height: 20),
            if (!link.hasAccount && link.inviteCode != null) ...[
              InviteCodeCard(
                code: link.inviteCode!,
                patientName: link.name,
                loadPhone: () => LinkService.patientPhone(link.patientId),
              ),
              const SizedBox(height: 20),
            ],
            Text(s.t('patient_scans'),
                style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
            if (!link.shareAllScans) ...[
              const SizedBox(height: 6),
              const _HiddenNote(textKey: 'only_my_scans', icon: Icons.lock_outline),
            ],
            const SizedBox(height: 10),
            StreamBuilder<List<ScanResult>>(
              stream: ScanService.watch(link.patientId,
                  onlyBy: link.shareAllScans ? null : AuthService.currentUser!.uid),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Text(s.t('auth_err_generic'),
                      style: const TextStyle(color: AppColors.danger));
                }
                if (!snap.hasData) return const SkeletonList(count: 3);
                final scans = snap.data!;
                if (scans.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(s.t('patient_no_scans'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.muted)),
                  );
                }
                return Column(
                  children: [
                    for (final (i, scan) in scans.indexed)
                      FadeSlideIn(
                        key: ValueKey(scan.id),
                        index: i,
                        child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ScanTile(
                          scan: scan,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => ResultScreen(result: scan, patient: link))),
                        ),
                      )),
                  ],
                );
              },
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

/// Full-page message: the link is gone, or the patient paused sharing.
class _Notice extends StatelessWidget {
  final String name;
  final IconData icon;
  final String titleKey;
  final String bodyKey;
  const _Notice(
      {required this.name, required this.icon, required this.titleKey, required this.bodyKey});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(alignment: AlignmentDirectional.centerStart, child: BackSquareButton()),
              const Spacer(),
              Icon(icon, size: 56, color: AppColors.muted),
              const SizedBox(height: 16),
              Text(s.t(titleKey).replaceAll('{name}', name),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(s.t(bodyKey),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted, height: 1.5)),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small grey note where the patient chose not to share something.
class _HiddenNote extends StatelessWidget {
  final String textKey;
  final IconData icon;
  const _HiddenNote({required this.textKey, required this.icon});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F3F5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(s.t(textKey),
                style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          ),
        ],
      ),
    );
  }
}

/// The second warning before removing a patient. Going back is the big button.
class _LastWarningDialog extends StatelessWidget {
  final PatientLink link;
  const _LastWarningDialog({required this.link});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final permanent = !link.hasAccount;
    return AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 40),
      title: Text(s.t('remove_last_title')),
      content: Text(
          s
              .t(permanent ? 'remove_last_perm' : 'remove_last_link')
              .replaceAll('{name}', link.name),
          style: const TextStyle(height: 1.5)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text(s.t(permanent ? 'remove_last_yes_perm' : 'remove_last_yes_link')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: Text(s.t('remove_last_no')),
        ),
      ],
    );
  }
}

/// Confirms removing a patient, saying exactly what will happen.
/// A file with no account is deleted for good, so the doctor types the
/// patient's name to confirm.
class RemovePatientDialog extends StatefulWidget {
  final PatientLink link;
  const RemovePatientDialog({super.key, required this.link});

  @override
  State<RemovePatientDialog> createState() => _RemovePatientDialogState();
}

class _RemovePatientDialogState extends State<RemovePatientDialog> {
  final ctrl = TextEditingController();

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  bool get _permanent => !widget.link.hasAccount;
  bool get _typedOk => ctrl.text.trim() == widget.link.name.trim();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final name = widget.link.name;
    final points = _permanent
        ? ['remove_perm_1', 'remove_perm_2', 'remove_perm_3']
        : ['remove_link_1', 'remove_link_2', 'remove_link_3'];
    return AlertDialog(
      icon: Icon(_permanent ? Icons.delete_forever_outlined : Icons.person_remove_outlined,
          color: AppColors.danger, size: 36),
      title: Text(s.t(_permanent ? 'remove_perm_title' : 'remove_link_title')
          .replaceAll('{name}', name)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final k in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 7),
                      child: CircleAvatar(radius: 3, backgroundColor: AppColors.muted),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s.t(k), style: const TextStyle(height: 1.4))),
                  ],
                ),
              ),
            if (_permanent) ...[
              const SizedBox(height: 8),
              Text(s.t('type_name_to_confirm').replaceAll('{name}', name),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(hintText: name),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s.t('cancel'))),
        FilledButton(
          onPressed: (!_permanent || _typedOk) ? () => Navigator.of(context).pop(true) : null,
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          child: Text(s.t(_permanent ? 'delete_forever' : 'remove')),
        ),
      ],
    );
  }
}
