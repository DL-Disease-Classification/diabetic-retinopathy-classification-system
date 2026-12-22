import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/team_note_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// "Care team notes" box on the doctor's patient page.
/// Every doctor linked to the patient sees and adds to it; the patient doesn't.
class TeamNotesSection extends StatelessWidget {
  final String patientId;
  const TeamNotesSection({super.key, required this.patientId});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final myUid = AuthService.currentUser?.uid;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: AppTheme.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.assignment_outlined, size: 22, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(s.t('team_notes'),
                    style: const TextStyle(
                        fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(s.t('team_notes_sub'),
              style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          const SizedBox(height: 10),
          StreamBuilder<List<TeamNote>>(
            stream: TeamNoteService.watch(patientId),
            builder: (context, snap) {
              if (snap.hasError) {
                return Text(s.t('auth_err_generic'),
                    style: const TextStyle(color: AppColors.danger));
              }
              if (!snap.hasData) return const SkeletonList(count: 1);
              final notes = snap.data!;
              if (notes.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(s.t('team_notes_empty'),
                      style: const TextStyle(color: AppColors.muted)),
                );
              }
              return Column(
                children: [
                  for (final (i, n) in notes.indexed)
                    FadeSlideIn(
                      key: ValueKey(n.id),
                      index: i,
                      child: _NoteTile(
                        note: n,
                        onDelete: n.doctorId == myUid ? () => _delete(context, n) : null,
                      ),
                    ),
                ],
              );
            },
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.white,
                shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                builder: (_) => _AddNoteSheet(patientId: patientId),
              ),
              icon: const Icon(Icons.add, size: 20),
              label: Text(s.t('add_team_note')),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, TeamNote n) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.t('delete_team_note')),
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
    if (ok == true) await TeamNoteService.delete(patientId, n.id);
  }
}

class _NoteTile extends StatelessWidget {
  final TeamNote note;
  final VoidCallback? onDelete;
  const _NoteTile({required this.note, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    const amberInk = Color(0xFF8A5300);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: note.important ? const Color(0xFFFFF4E5) : AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: note.important ? Border.all(color: const Color(0xFFF2C98A)) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (note.important) ...[
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(Icons.warning_amber_rounded, size: 20, color: amberInk),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(note.text,
                    style: TextStyle(
                      fontSize: AppText.body,
                      height: 1.45,
                      fontWeight: note.important ? FontWeight.w600 : FontWeight.w400,
                      color: note.important ? amberInk : AppColors.ink,
                    )),
                const SizedBox(height: 4),
                Text(
                  '${s.t('by_doctor').replaceAll('{name}', note.doctorName)} · '
                  '${formatDate(note.createdAt, s.isArabic)}',
                  style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: s.t('delete_team_note'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

class _AddNoteSheet extends StatefulWidget {
  final String patientId;
  const _AddNoteSheet({required this.patientId});

  @override
  State<_AddNoteSheet> createState() => _AddNoteSheetState();
}

class _AddNoteSheetState extends State<_AddNoteSheet> {
  final ctrl = TextEditingController();
  bool important = false;
  bool saving = false;
  String? errorKey;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (ctrl.text.trim().isEmpty) {
      setState(() => errorKey = 'required_field');
      return;
    }
    setState(() {
      saving = true;
      errorKey = null;
    });
    try {
      await TeamNoteService.add(widget.patientId, ctrl.text,
          important: important, doctorName: AppState.instance.userName);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.t('add_team_note'),
              style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(s.t('team_notes_sub'),
              style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          const SizedBox(height: 14),
          TextField(
            controller: ctrl,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(hintText: s.t('team_note_hint')),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: important,
            onChanged: (v) => setState(() => important = v),
            secondary: const Icon(Icons.warning_amber_rounded, color: Color(0xFF8A5300)),
            title: Text(s.t('mark_important')),
            subtitle: Text(s.t('mark_important_sub'),
                style: const TextStyle(fontSize: AppText.small)),
          ),
          if (errorKey != null) ...[
            const SizedBox(height: 8),
            Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
          ],
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: saving ? null : _save,
            child: saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(s.t('save')),
          ),
        ],
      ),
    );
  }
}
