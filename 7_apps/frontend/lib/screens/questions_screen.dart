import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/question_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Opens the list. On Home near an appointment, and always on "My health".
class QuestionsTile extends StatefulWidget {
  final String patientId;
  const QuestionsTile({super.key, required this.patientId});

  @override
  State<QuestionsTile> createState() => _QuestionsTileState();
}

class _QuestionsTileState extends State<QuestionsTile> {
  late final stream = QuestionService.watch(widget.patientId);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Material(
      color: Colors.white,
      elevation: AppTheme.elevation,
      shadowColor: AppTheme.shadow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => QuestionsScreen(patientId: widget.patientId))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const SectionIcon(Icons.help_outline_rounded, SectionStyle.eye),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.t('q_title'),
                        style: const TextStyle(
                            fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
                    StreamBuilder<List<Question>>(
                      stream: stream,
                      builder: (context, snap) {
                        final left =
                            (snap.data ?? const <Question>[]).where((q) => !q.done).length;
                        return Text(
                            left == 0
                                ? s.t('q_tile_empty')
                                : s.t('q_left').replaceAll('{n}', '$left'),
                            style: const TextStyle(
                                fontSize: AppText.small, color: AppColors.muted));
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Flips by itself in Arabic
              const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Write a question, tick it once it was asked.
class QuestionsScreen extends StatefulWidget {
  final String patientId;
  const QuestionsScreen({super.key, required this.patientId});

  @override
  State<QuestionsScreen> createState() => _QuestionsScreenState();
}

class _QuestionsScreenState extends State<QuestionsScreen> {
  late final stream = QuestionService.watch(widget.patientId);
  final ctrl = TextEditingController();

  static const _ideas = ['q_idea_1', 'q_idea_2', 'q_idea_3', 'q_idea_4'];

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  /// Doesn't wait for the server; shows a message if it refuses.
  void _run(Future<void> work) {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    work.then((_) {}, onError: (Object _) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('h_failed'))));
    });
  }

  void _add() {
    final text = ctrl.text.trim();
    if (text.isEmpty) return;
    _run(QuestionService.add(widget.patientId, text));
    ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<Question>>(
          stream: stream,
          builder: (context, snap) {
            final list = snap.data ?? const <Question>[];
            final ideas = [
              for (final k in _ideas)
                if (!list.any((q) => q.text == s.t(k))) k,
            ];
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                Row(
                  children: [
                    const BackSquareButton(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(s.t('q_title'),
                          style: const TextStyle(
                              fontSize: AppText.title, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(s.t('q_private'),
                    style: const TextStyle(height: 1.45, color: AppColors.muted)),
                const SizedBox(height: 16),
                TextField(
                  controller: ctrl,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: QuestionService.maxLength,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(hintText: s.t('q_hint')),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: Text(s.t('q_add')),
                ),
                const SizedBox(height: 20),
                if (snap.hasError)
                  Text(s.t('auth_err_generic'), style: const TextStyle(color: AppColors.danger))
                else if (!snap.hasData)
                  const SkeletonList(count: 2)
                else ...[
                  for (final q in list)
                    Padding(
                      key: ValueKey(q.id),
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _QuestionRow(
                        question: q,
                        onDone: (v) =>
                            _run(QuestionService.setDone(widget.patientId, q.id, v)),
                        onDelete: () => _run(QuestionService.delete(widget.patientId, q.id)),
                      ),
                    ),
                  if (ideas.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(s.t('q_ideas'),
                        style: const TextStyle(
                            fontSize: AppText.body, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    for (final k in ideas)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => _run(QuestionService.add(widget.patientId, s.t(k))),
                          icon: const Icon(Icons.add, size: 20),
                          label: Text(s.t(k)),
                        ),
                      ),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _QuestionRow extends StatelessWidget {
  final Question question;
  final void Function(bool) onDone;
  final VoidCallback onDelete;
  const _QuestionRow(
      {required this.question, required this.onDone, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final q = question;
    return Material(
      color: Colors.white,
      elevation: AppTheme.elevation,
      shadowColor: AppTheme.shadow,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: CheckboxListTile(
              value: q.done,
              onChanged: (v) => onDone(v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: const EdgeInsetsDirectional.only(start: 6),
              activeColor: AppColors.success,
              title: Text(q.text,
                  style: TextStyle(
                      fontSize: AppText.body,
                      height: 1.4,
                      color: q.done ? AppColors.muted : AppColors.ink)),
              subtitle: q.done
                  ? Text(s.t('q_asked'),
                      style: const TextStyle(
                          fontSize: AppText.small,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success))
                  : null,
            ),
          ),
          IconButton(
            tooltip: s.t('delete'),
            icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
