import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/private_note_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// "My private notes" box: only the doctor who wrote them sees them.
/// On the patient's page (whole file) and on a scan's page ([scanId]).
class PrivateNotesSection extends StatelessWidget {
  final String patientId;
  final String? scanId;
  const PrivateNotesSection({super.key, required this.patientId, this.scanId});

  Future<void> _write(BuildContext context, {PrivateNote? note}) async {
    final s = S.of(context);
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(initial: note?.text ?? ''),
    );
    if (text == null || text.trim().isEmpty) return;
    try {
      if (note == null) {
        await PrivateNoteService.add(patientId, text, scanId: scanId);
      } else {
        await PrivateNoteService.edit(patientId, note.id, text);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.t('auth_err_generic'))));
      }
    }
  }

  Future<void> _delete(BuildContext context, PrivateNote note) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(s.t('private_note_delete')),
        content: Text(s.t('private_note_delete_body')),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(s.t('cancel'))),
          TextButton(
            onPressed: () => Navigator.of(d).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(s.t('delete')),
          ),
        ],
      ),
    );
    if (ok == true) await PrivateNoteService.delete(patientId, note.id);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F4FB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCD6EE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_outline, size: 22, color: Color(0xFF4F3F8F)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(s.t(scanId == null ? 'private_notes' : 'private_notes_scan'),
                    style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(s.t('private_notes_sub'),
              style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          const SizedBox(height: 10),
          StreamBuilder<List<PrivateNote>>(
            stream: PrivateNoteService.watch(patientId, scanId: scanId),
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
                  child: Text(s.t('private_notes_empty'),
                      style: const TextStyle(color: AppColors.muted)),
                );
              }
              return Column(
                children: [
                  for (final (i, n) in notes.indexed)
                    FadeSlideIn(
                      key: ValueKey(n.id),
                      index: i,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(n.text,
                                      style: const TextStyle(fontSize: AppText.body, height: 1.5)),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatDate(n.createdAt, s.isArabic) +
                                        (n.edited ? ' · ${s.t('edited')}' : ''),
                                    style: const TextStyle(
                                        fontSize: AppText.caption, color: AppColors.muted),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: s.t('edit'),
                              icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.muted),
                              onPressed: () => _write(context, note: n),
                            ),
                            IconButton(
                              tooltip: s.t('delete'),
                              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
                              onPressed: () => _delete(context, n),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => _write(context),
              icon: const Icon(Icons.add, color: Color(0xFF4F3F8F)),
              label: Text(s.t('private_note_add'),
                  style: const TextStyle(color: Color(0xFF4F3F8F))),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteDialog extends StatefulWidget {
  final String initial;
  const _NoteDialog({required this.initial});

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final ctrl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.lock_outline, color: Color(0xFF4F3F8F)),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t(widget.initial.isEmpty ? 'private_note_add' : 'edit'))),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.t('private_notes_sub'),
              style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          const SizedBox(height: 10),
          TextField(
            controller: ctrl,
            autofocus: true,
            maxLines: 5,
            minLines: 3,
            decoration: InputDecoration(hintText: s.t('private_note_hint')),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.t('cancel'))),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(ctrl.text),
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: Text(s.t('save')),
        ),
      ],
    );
  }
}
