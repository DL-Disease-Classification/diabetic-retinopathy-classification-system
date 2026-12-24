import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/appointment_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'glucose_widgets.dart' show formatTime;

const _amber = Color(0xFF8A5300);
const _amberSoft = Color(0xFFFFF4E5);

IconData _icon(AppointmentType t) => switch (t) {
      AppointmentType.visit => Icons.medical_services_outlined,
      AppointmentType.eye => Icons.remove_red_eye_outlined,
      AppointmentType.lab => Icons.science_outlined,
    };

/// "Sunday, 27 Dec 2026"
String _day(DateTime d, S s) {
  final name = s.t('weekday_${d.weekday}');
  return '$name${s.isArabic ? '،' : ','} ${formatDate(d, s.isArabic)}';
}

/// "Today", "Tomorrow", "In 5 days"
String _left(Appointment a, S s) {
  final n = a.daysLeft;
  if (n <= 0) return s.t('appt_today');
  if (n == 1) return s.t('appt_tomorrow');
  if (n == 2) return s.t('appt_in_2');
  return s.t(n <= 10 ? 'appt_in_days' : 'appt_in_days_many').replaceAll('{n}', '$n');
}

// ---------------------------------------------------------------------------
// Patient side
// ---------------------------------------------------------------------------

/// Patient's home: the next appointment in big letters, orange when it's two
/// days away or less, then any others in short.
class NextAppointmentCard extends StatelessWidget {
  final List<Appointment> list; // soonest first
  const NextAppointmentCard({super.key, required this.list});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final i = list.indexWhere((a) => !a.cancelled);
    final next = i < 0 ? null : list[i];
    final others = [for (final a in list) if (a != next) a];

    if (next == null && others.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: AppTheme.card(radius: 16),
        child: Row(
          children: [
            const Icon(Icons.event_outlined, color: AppColors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(s.t('appt_none'), style: const TextStyle(color: AppColors.muted)),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (next != null) _BigCard(next),
        for (final a in others)
          Padding(
            padding: EdgeInsets.only(top: next == null && a == others.first ? 0 : 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: AppTheme.card(radius: 14),
              child: _AppointmentLine(a, showDoctor: true),
            ),
          ),
      ],
    );
  }
}

class _BigCard extends StatelessWidget {
  final Appointment a;
  const _BigCard(this.a);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final ink = a.soon ? _amber : AppColors.primaryDark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: a.soon ? _amberSoft : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: a.soon ? const Color(0xFFF0C78A) : const Color(0xFFBFDCE6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(a.soon ? Icons.notifications_active_outlined : Icons.event_outlined, color: ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(s.t(a.soon ? 'appt_soon' : 'appt_next'),
                    style: TextStyle(
                        fontSize: AppText.subtitle, fontWeight: FontWeight.w700, color: ink)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(20)),
                child: Text(_left(a, s),
                    style: const TextStyle(
                        fontSize: AppText.small, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(_day(a.at, s),
              style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('${s.t('appt_at')} ${formatTime(context, a.at)}',
              style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(_icon(a.type), size: 20, color: ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    '${s.t('appt_type_${a.type.name}')} · '
                    '${s.t('by_doctor').replaceAll('{name}', a.doctorName)}',
                    style: const TextStyle(fontSize: AppText.body)),
              ),
            ],
          ),
          if (a.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(a.note, style: const TextStyle(fontSize: AppText.body, height: 1.45)),
          ],
          if (a.changed) ...[
            const SizedBox(height: 8),
            Text(s.t('appt_changed'),
                style: const TextStyle(
                    fontSize: AppText.small, fontWeight: FontWeight.w700, color: _amber)),
          ],
        ],
      ),
    );
  }
}

/// One appointment in short: what, when, and "cancelled" if it was.
class _AppointmentLine extends StatelessWidget {
  final Appointment a;
  final bool showDoctor;
  const _AppointmentLine(this.a, {this.showDoctor = false});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(a.cancelled ? Icons.event_busy_outlined : _icon(a.type),
            size: 22, color: a.cancelled ? AppColors.danger : AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (a.cancelled)
                Text(s.t('appt_cancelled'),
                    style: const TextStyle(
                        fontSize: AppText.body,
                        fontWeight: FontWeight.w700,
                        color: AppColors.danger)),
              Text('${_day(a.at, s)} · ${formatTime(context, a.at)}',
                  style: TextStyle(
                      fontSize: AppText.body,
                      fontWeight: FontWeight.w600,
                      color: a.cancelled ? AppColors.muted : AppColors.ink,
                      decoration: a.cancelled ? TextDecoration.lineThrough : null)),
              const SizedBox(height: 2),
              Text(
                  [
                    s.t('appt_type_${a.type.name}'),
                    if (showDoctor) s.t('by_doctor').replaceAll('{name}', a.doctorName),
                    if (!a.cancelled) _left(a, s),
                  ].join(' · '),
                  style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
              if (a.note.isNotEmpty && !a.cancelled) ...[
                const SizedBox(height: 4),
                Text(a.note, style: const TextStyle(fontSize: AppText.body, height: 1.4)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Doctor side
// ---------------------------------------------------------------------------

/// Patient's page: the appointments this doctor set, with add / edit / cancel.
class AppointmentsSection extends StatefulWidget {
  final String patientId;
  const AppointmentsSection({super.key, required this.patientId});

  @override
  State<AppointmentsSection> createState() => _AppointmentsSectionState();
}

class _AppointmentsSectionState extends State<AppointmentsSection> {
  late final stream = AppointmentService.watchMine(widget.patientId);

  /// Doesn't wait for the server: the list updates right away, and an error
  /// shows up if the server refuses.
  Future<void> _run(Future<void> work, S s, ScaffoldMessengerState messenger) async {
    try {
      await work;
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('appt_failed'))));
    }
  }

  Future<void> _open([Appointment? old]) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final r = await showModalBottomSheet<_Draft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _AppointmentSheet(old: old),
    );
    if (r == null) return;
    _run(
      old == null
          ? AppointmentService.add(widget.patientId,
              at: r.at, type: r.type, note: r.note, doctorName: AppState.instance.userName)
          : AppointmentService.edit(widget.patientId, old, at: r.at, type: r.type, note: r.note),
      s,
      messenger,
    );
  }

  Future<void> _cancel(Appointment a) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.t('appt_cancel_title')),
        content: Text(s.t('appt_cancel_body')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(s.t('appt_keep'))),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(s.t('appt_cancel')),
          ),
        ],
      ),
    );
    if (ok == true) _run(AppointmentService.cancel(widget.patientId, a.id), s, messenger);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: AppTheme.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.event_outlined, size: 22, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(s.t('appt_title'),
                    style: const TextStyle(
                        fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          StreamBuilder<List<Appointment>>(
            stream: stream,
            builder: (context, snap) {
              if (snap.hasError) {
                return Text(s.t('auth_err_generic'),
                    style: const TextStyle(color: AppColors.danger));
              }
              if (!snap.hasData) return const SkeletonList(count: 1);
              final list = snap.data!;
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(s.t('appt_none_doctor'),
                      style: const TextStyle(color: AppColors.muted)),
                );
              }
              return Column(
                children: [
                  for (final a in list)
                    Padding(
                      key: ValueKey(a.id),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _AppointmentLine(a)),
                          if (!a.cancelled) ...[
                            IconButton(
                              tooltip: s.t('edit'),
                              icon: const Icon(Icons.edit_outlined,
                                  size: 20, color: AppColors.muted),
                              onPressed: () => _open(a),
                            ),
                            IconButton(
                              tooltip: s.t('appt_cancel'),
                              icon: const Icon(Icons.event_busy_outlined,
                                  size: 20, color: AppColors.danger),
                              onPressed: () => _cancel(a),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => _open(),
              icon: const Icon(Icons.add, size: 20),
              label: Text(s.t('appt_add')),
            ),
          ),
        ],
      ),
    );
  }
}

class _Draft {
  final DateTime at;
  final AppointmentType type;
  final String note;
  const _Draft(this.at, this.type, this.note);
}

class _AppointmentSheet extends StatefulWidget {
  final Appointment? old;
  const _AppointmentSheet({this.old});

  @override
  State<_AppointmentSheet> createState() => _AppointmentSheetState();
}

class _AppointmentSheetState extends State<_AppointmentSheet> {
  late final noteCtrl = TextEditingController(text: widget.old?.note ?? '');
  late AppointmentType type = widget.old?.type ?? AppointmentType.visit;
  late DateTime at = widget.old?.at ?? _nextWeek();
  String? errorKey;

  /// A week from now at 10:00.
  static DateTime _nextWeek() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + 7, 10);
  }

  @override
  void dispose() {
    noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: at.isBefore(now) ? now : at,
      firstDate: now,
      lastDate: DateTime(now.year + 2, now.month, now.day),
    );
    if (date == null || !mounted) return;
    setState(() {
      at = DateTime(date.year, date.month, date.day, at.hour, at.minute);
      errorKey = null;
    });
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(at));
    if (time == null || !mounted) return;
    setState(() {
      at = DateTime(at.year, at.month, at.day, time.hour, time.minute);
      errorKey = null;
    });
  }

  void _save() {
    if (!at.isAfter(DateTime.now())) {
      setState(() => errorKey = 'appt_past');
      return;
    }
    Navigator.of(context).pop(_Draft(at, type, noteCtrl.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.t(widget.old == null ? 'appt_add' : 'appt_edit'),
                style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in AppointmentType.values)
                  ChoiceChip(
                    label: Text(s.t('appt_type_${t.name}')),
                    selected: type == t,
                    onSelected: (_) => setState(() => type = t),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(_day(at, s)),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule, size: 20),
              label: Text(formatTime(context, at)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(hintText: s.t('appt_note_hint')),
            ),
            if (errorKey != null) ...[
              const SizedBox(height: 10),
              Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 18),
            ElevatedButton(onPressed: _save, child: Text(s.t('save'))),
          ],
        ),
      ),
    );
  }
}
