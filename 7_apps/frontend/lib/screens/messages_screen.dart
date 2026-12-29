import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/message_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Doctor's messages for one patient.
///
/// Doctor ([patientName] != null): sees their own messages and writes new ones.
/// Patient ([patientName] == null): an inbox with one row per doctor (latest
/// message, unread count). Tapping a doctor opens [DoctorThreadScreen] with
/// only that doctor's messages, so several doctors don't get mixed up.
class MessagesScreen extends StatefulWidget {
  final String patientId;
  final String? patientName;
  const MessagesScreen({super.key, required this.patientId, this.patientName});

  bool get isDoctor => patientName != null;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final ctrl = TextEditingController();
  bool sending = false;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() => sending = true);
    // Don't wait for the server: the message appears in the list right away.
    MessageService.send(widget.patientId, text, doctorName: AppState.instance.userName)
        .catchError((Object e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(S.of(context).t(AuthService.errorKey(e)))));
      }
    });
    ctrl.clear();
    setState(() => sending = false);
  }

  Future<void> _delete(DoctorMessage m) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.t('delete_message')),
        content: Text(s.t('delete_message_body')),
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
    if (ok != true) return;
    try {
      await MessageService.delete(widget.patientId, m.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('delete_message_failed'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isDoctor) return _Inbox(patientId: widget.patientId);
    final s = S.of(context);
    final myUid = AuthService.currentUser?.uid;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  const BackSquareButton(),
                  const SizedBox(width: 12),
                  Text(s.t(widget.isDoctor ? 'my_messages' : 'doctor_messages'),
                      style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            if (widget.isDoctor)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: PatientBanner(name: widget.patientName!),
              ),
            Expanded(
              child: StreamBuilder<List<DoctorMessage>>(
                stream: widget.isDoctor
                    ? MessageService.watchMine(widget.patientId)
                    : MessageService.watch(widget.patientId),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Center(child: Text(s.t('auth_err_generic')));
                  }
                  if (!snap.hasData) {
                    return const Center(
                        child: CircularProgressIndicator(color: AppColors.primary));
                  }
                  final list = snap.data!;
                  if (list.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          s.t(widget.isDoctor ? 'no_messages_doctor' : 'no_messages'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final m = list[i];
                      return MessageCard(
                        message: m,
                        onDelete: widget.isDoctor && m.doctorId == myUid && !m.deleted
                            ? () => _delete(m)
                            : null,
                      );
                    },
                  );
                },
              ),
            ),
            if (widget.isDoctor) _composer(s),
          ],
        ),
      ),
    );
  }

  Widget _composer(S s) => Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: ctrl,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(hintText: s.t('write_message')),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: AppColors.primary),
              tooltip: s.t('send'),
              onPressed: sending ? null : _send,
              icon: const Icon(Icons.send_rounded), // flips by itself in Arabic
            ),
          ],
        ),
      );
}

/// Shown in place of the text of a message the doctor deleted.
class _DeletedText extends StatelessWidget {
  const _DeletedText();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.block, size: 18, color: AppColors.muted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(S.of(context).t('message_deleted'),
                style: const TextStyle(
                    fontSize: AppText.body, height: 1.5, color: AppColors.muted)),
          ),
        ],
      );
}

/// One message: text, doctor's name, date. Unread ones get a colored edge.
class MessageCard extends StatelessWidget {
  final DoctorMessage message;
  final VoidCallback? onDelete;
  final int? maxLines;
  final VoidCallback? onTap;
  const MessageCard({super.key, required this.message, this.onDelete, this.maxLines, this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final m = message;
    return Material(
      color: m.unread ? AppColors.primarySoft : Colors.white,
      elevation: AppTheme.elevation,
      shadowColor: AppTheme.shadow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: m.unread ? const Color(0xFFBFDCE6) : Colors.transparent),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Icons.mail_outline, size: 20, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (m.deleted)
                      const _DeletedText()
                    else
                      Text(m.text,
                          maxLines: maxLines,
                          overflow: maxLines == null ? null : TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: AppText.body, height: 1.5)),
                    const SizedBox(height: 6),
                    Text(
                      '${s.t('by_doctor').replaceAll('{name}', m.doctorName)} · '
                      '${formatDate(m.createdAt, s.isArabic)}',
                      style: const TextStyle(fontSize: AppText.small, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: s.t('delete_message'),
                  icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
                  onPressed: onDelete,
                )
              else
                const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Patient side: inbox by doctor + one doctor's messages
// ---------------------------------------------------------------------------

/// Time for today's messages, the date for older ones.
String _when(DateTime d, S s) {
  final now = DateTime.now();
  if (d.year == now.year && d.month == now.month && d.day == now.day) {
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
  return formatDate(d, s.isArabic);
}

/// One doctor's messages, newest first.
class _Thread {
  final String doctorId;
  final String doctorName;
  final List<DoctorMessage> messages;
  _Thread(this.doctorId, this.doctorName, this.messages);

  DoctorMessage get latest => messages.first;
  int get unread => messages.where((m) => m.unread).length;
}

class _Inbox extends StatelessWidget {
  final String patientId;
  const _Inbox({required this.patientId});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(
                children: [
                  const BackSquareButton(),
                  const SizedBox(width: 12),
                  Text(s.t('doctor_messages'),
                      style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(s.t('inbox_sub'),
                  style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
            ),
            Expanded(
              child: StreamBuilder<List<DoctorMessage>>(
                stream: MessageService.watch(patientId),
                builder: (context, snap) {
                  if (snap.hasError) return Center(child: Text(s.t('auth_err_generic')));
                  if (!snap.hasData) return const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: SkeletonList(count: 3));
                  // Group by doctor; the doctor with the newest message first
                  final byDoctor = <String, List<DoctorMessage>>{};
                  for (final m in snap.data!) {
                    byDoctor.putIfAbsent(m.doctorId, () => []).add(m);
                  }
                  final threads = [
                    for (final e in byDoctor.entries)
                      _Thread(e.key, e.value.first.doctorName, e.value),
                  ]..sort((a, b) => b.latest.createdAt.compareTo(a.latest.createdAt));

                  if (threads.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.mark_email_read_outlined,
                                size: 52, color: Color(0xFF9DBFCB)),
                            const SizedBox(height: 10),
                            Text(s.t('no_messages'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.muted)),
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    itemCount: threads.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => FadeSlideIn(
                      key: ValueKey(threads[i].doctorId),
                      index: i,
                      child: _ThreadTile(patientId: patientId, thread: threads[i]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A doctor's row in the inbox: name, latest message, time, unread count.
class _ThreadTile extends StatelessWidget {
  final String patientId;
  final _Thread thread;
  const _ThreadTile({required this.patientId, required this.thread});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = thread;
    final unread = t.unread;
    final name = s.t('by_doctor').replaceAll('{name}', t.doctorName);
    return Material(
      color: unread > 0 ? AppColors.primarySoft : Colors.white,
      elevation: AppTheme.elevation,
      shadowColor: AppTheme.shadow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: unread > 0 ? const Color(0xFFBFDCE6) : Colors.transparent),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => DoctorThreadScreen(
              patientId: patientId, doctorId: t.doctorId, doctorName: t.doctorName),
        )),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: unread > 0 ? AppColors.primary : AppColors.primarySoft,
                child: Icon(Icons.medical_services_outlined,
                    color: unread > 0 ? Colors.white : AppColors.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(name,
                              style: TextStyle(
                                  fontSize: AppText.subtitle,
                                  fontWeight: unread > 0 ? FontWeight.w800 : FontWeight.w600)),
                        ),
                        Text(_when(t.latest.createdAt, s),
                            style: TextStyle(
                                fontSize: AppText.caption,
                                color: unread > 0 ? AppColors.primaryDark : AppColors.muted,
                                fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w400)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(t.latest.deleted ? s.t('message_deleted') : t.latest.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: AppText.body,
                                  color: unread > 0 ? AppColors.ink : AppColors.muted)),
                        ),
                        if (unread > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text('$unread',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: AppText.caption,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(s.t('messages_count').replaceAll('{n}', '${t.messages.length}'),
                        style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One doctor's messages to the patient, oldest at the top like a chat,
/// grouped by day. Opening it marks that doctor's messages as read.
class DoctorThreadScreen extends StatelessWidget {
  final String patientId;
  final String doctorId;
  final String doctorName;
  const DoctorThreadScreen(
      {super.key, required this.patientId, required this.doctorId, required this.doctorName});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  const BackSquareButton(),
                  const SizedBox(width: 12),
                  const CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(Icons.medical_services_outlined, color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s.t('by_doctor').replaceAll('{name}', doctorName),
                        style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: StreamBuilder<List<DoctorMessage>>(
                stream: MessageService.watch(patientId),
                builder: (context, snap) {
                  if (snap.hasError) return Center(child: Text(s.t('auth_err_generic')));
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator(color: AppColors.primary));
                  }
                  final mine = snap.data!.where((m) => m.doctorId == doctorId).toList();
                  MessageService.markAllRead(patientId, mine);
                  final list = mine.reversed.toList(); // oldest first, like a chat

                  final rows = <Widget>[];
                  String? lastDay;
                  for (final m in list) {
                    final day = formatDate(m.createdAt, s.isArabic);
                    if (day != lastDay) {
                      rows.add(_DayChip(text: day));
                      lastDay = day;
                    }
                    rows.add(_Bubble(message: m));
                  }
                  return ListView(
                    reverse: true, // starts at the newest message
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    children: rows.reversed.toList(),
                  );
                },
              ),
            ),
            // One-way: say so instead of showing a reply box
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              color: Colors.white,
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 18, color: AppColors.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(s.t('thread_one_way'),
                        style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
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

class _DayChip extends StatelessWidget {
  final String text;
  const _DayChip({required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFE6EDF1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(text, style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
        ),
      );
}

/// A message bubble on the doctor's side of the chat.
class _Bubble extends StatelessWidget {
  final DoctorMessage message;
  const _Bubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final m = message;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.border),
            borderRadius: const BorderRadiusDirectional.only(
              topStart: Radius.circular(4),
              topEnd: Radius.circular(16),
              bottomStart: Radius.circular(16),
              bottomEnd: Radius.circular(16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (m.deleted)
                const _DeletedText()
              else
                Text(m.text, style: const TextStyle(fontSize: AppText.body, height: 1.5)),
              const SizedBox(height: 4),
              Text(
                '${m.createdAt.hour.toString().padLeft(2, '0')}:'
                '${m.createdAt.minute.toString().padLeft(2, '0')}',
                style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
