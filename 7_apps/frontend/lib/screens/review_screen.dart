import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../services/scan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/heatmap_view.dart';
import 'result_screen.dart';

/// Doctor reviews the model's result before it goes into the patient's file:
/// can change the grade and add a note, then confirms with "Save to X's file".
///
/// [existing] = true -> editing a scan that was already saved.
class ReviewScreen extends StatefulWidget {
  final PatientLink patient;
  final ScanResult scan;
  final bool existing;
  const ReviewScreen({
    super.key,
    required this.patient,
    required this.scan,
    this.existing = false,
  });

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late int grade = widget.scan.grade;
  late final noteCtrl = TextEditingController(text: widget.scan.note ?? '');
  bool saving = false;
  String? errorKey;

  @override
  void dispose() {
    noteCtrl.dispose();
    super.dispose();
  }

  ScanResult get _current => widget.scan.copyWith(grade: grade, note: noteCtrl.text.trim());

  Future<void> _save() async {
    final s = S.of(context);
    setState(() {
      saving = true;
      errorKey = null;
    });
    try {
      final pid = widget.patient.patientId;
      if (widget.existing) {
        await ScanService.update(pid, _current);
      } else {
        ScanService.save(
          pid,
          _current.copyWith(
            doctorId: AuthService.currentUser?.uid,
            doctorName: AppState.instance.userName,
          ),
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('scan_saved'))));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  /// Leaving a new, unsaved scan asks first.
  Future<bool> _confirmDiscard() async {
    if (widget.existing) return true;
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.t('discard_title')),
        content: Text(s.t('discard_body')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.t('cancel'))),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(s.t('discard')),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _back() async {
    if (await _confirmDiscard() && mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final aiGrade = widget.scan.aiGrade;

    return PopScope(
      canPop: widget.existing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back(); // Android back button on a new scan
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  children: [
                    Row(
                      children: [
                        BackSquareButton(onTap: _back),
                        const SizedBox(width: 12),
                        Text(s.t('review_title'),
                            style:
                                const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    PatientBanner(name: widget.patient.name),
                    const SizedBox(height: 16),

                    // Updates live as the doctor picks a grade
                    ResultCard(result: _current),
                    // Why the model chose this grade
                    if (widget.scan.analysedImage != null && widget.scan.heatmap != null) ...[
                      const SizedBox(height: 16),
                      HeatmapView(
                        photo: widget.scan.analysedImage!,
                        heatmap: widget.scan.heatmap!,
                        demo: widget.scan.isDemo,
                      ),
                    ],
                    const SizedBox(height: 20),

                    // Final grade
                    Text(s.t('final_grade'),
                        style: const TextStyle(fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      '${s.t('ai_estimate')}: $aiGrade · ${s.t('final_grade_hint')}',
                      style: const TextStyle(fontSize: AppText.body, color: AppColors.muted),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (var g = 0; g <= 4; g++) ...[
                          if (g > 0) const SizedBox(width: 8),
                          _GradeChip(
                            grade: g,
                            selected: grade == g,
                            isAi: aiGrade == g,
                            onTap: () => setState(() => grade = g),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Note
                    Text(s.t('doctor_note'),
                        style: const TextStyle(fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: noteCtrl,
                      minLines: 3,
                      maxLines: 6,
                      decoration: InputDecoration(hintText: s.t('note_hint')),
                    ),
                    if (errorKey != null) ...[
                      const SizedBox(height: 12),
                      Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: ElevatedButton.icon(
                  onPressed: saving ? null : _save,
                  icon: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined, size: 18),
                  label: Text(widget.existing
                      ? s.t('save_changes')
                      : s.t('save_to').replaceAll('{name}', widget.patient.name)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the 0–4 grade buttons. A small dot marks the model's grade.
class _GradeChip extends StatelessWidget {
  final int grade;
  final bool selected;
  final bool isAi;
  final VoidCallback onTap;
  const _GradeChip({
    required this.grade,
    required this.selected,
    required this.isAi,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sev = Severity.of(grade);
    return Expanded(
      child: Material(
        color: selected ? sev.soft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? sev.bar : AppColors.inputBorder,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Stack(
              children: [
                Center(
                  child: Text('$grade',
                      style: TextStyle(
                          fontSize: AppText.subtitle,
                          fontWeight: FontWeight.w700,
                          color: selected ? sev.ink : AppColors.ink)),
                ),
                if (isAi)
                  const PositionedDirectional(
                    top: 6,
                    end: 6,
                    child: Icon(Icons.auto_awesome, size: 12, color: AppColors.primary),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
