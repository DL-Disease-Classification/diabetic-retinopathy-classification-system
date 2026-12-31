import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/dose_stats.dart';
import '../models/medicine.dart';
import '../services/health_service.dart';
import '../theme/app_theme.dart';

/// The last 7 days of ticked doses, under the list of medicines. Shown to the
/// patient ([mine]) and to the doctors who can see the medicines.
class DoseWeek extends StatefulWidget {
  final String patientId;
  final List<Medicine> medicines;
  final bool mine;
  const DoseWeek(
      {super.key, required this.patientId, required this.medicines, required this.mine});

  @override
  State<DoseWeek> createState() => _DoseWeekState();
}

class _DoseWeekState extends State<DoseWeek> {
  late final stream = HealthService.watchDoses(widget.patientId);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    const muted = TextStyle(fontSize: AppText.small, height: 1.45, color: AppColors.muted);
    return StreamBuilder<(DoseLog, String?)>(
      stream: stream,
      builder: (context, snap) {
        if (!snap.hasData && !snap.hasError) return const SizedBox.shrink();
        final children = <Widget>[
          const Divider(height: 28, color: AppColors.border),
          Text(s.t('dose_week'),
              style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
        ];
        final (log, first) = snap.data ?? (const <String, Map<String, List<String>>>{}, null);
        if (snap.hasError) {
          children.add(Text(s.t('auth_err_generic'),
              style: const TextStyle(color: AppColors.danger)));
        } else if (first == null) {
          children.add(
              Text(s.t(widget.mine ? 'dose_start' : 'dose_start_doctor'), style: muted));
        } else {
          final stats = DoseStats.of(widget.medicines, log, first, DateTime.now());
          String of(int a, int b) =>
              s.t('dose_of').replaceAll('{a}', '$a').replaceAll('{b}', '$b');
          children.addAll([
            Text(
                stats.planned == 0
                    ? s.t('dose_none')
                    : '${s.t('dose_ticked')} ${of(stats.taken, stats.planned)}',
                style: const TextStyle(fontSize: AppText.body)),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final d in stats.days)
                  Expanded(
                    child: Semantics(
                      label: '${s.t('weekday_${d.date.weekday}')}: '
                          '${d.planned == 0 ? s.t('dose_none') : of(d.taken, d.planned)}',
                      excludeSemantics: true,
                      child: _DayCell(d),
                    ),
                  ),
              ],
            ),
            // Which medicine is being missed
            if (stats.byMedicine.length > 1) ...[
              const SizedBox(height: 10),
              for (final m in widget.medicines)
                if (stats.byMedicine[m.id] case (final a, final b) when b > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Expanded(
                            child: Text(m.name,
                                style: const TextStyle(fontSize: AppText.small))),
                        const SizedBox(width: 10),
                        Text(of(a, b),
                            style: const TextStyle(
                                fontSize: AppText.small, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
            ],
            const SizedBox(height: 10),
            Text(s.t(widget.mine ? 'dose_note' : 'dose_note_doctor'), style: muted),
          ]);
        }
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
      },
    );
  }
}

/// A day: a check when all doses were ticked, "1/2" when some were, a dash
/// when nothing was due.
class _DayCell extends StatelessWidget {
  final DoseDay day;
  const _DayCell(this.day);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final none = day.planned == 0;
    final full = !none && day.taken >= day.planned;
    final color = none
        ? AppColors.background
        : full
            ? AppColors.success
            : day.taken > 0
                ? const Color(0xFFFFF4E5)
                : Colors.white;
    return Column(
      children: [
        Text(s.t('dow_${day.date.weekday}'),
            maxLines: 1,
            overflow: TextOverflow.clip,
            softWrap: false,
            style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
        const SizedBox(height: 4),
        Container(
          height: 34,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: none || full
                    ? color
                    : day.taken > 0
                        ? const Color(0xFFD99A1E)
                        : AppColors.inputBorder),
          ),
          child: full
              ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(none ? '–' : '${day.taken}/${day.planned}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                          fontSize: AppText.small,
                          fontWeight: FontWeight.w700,
                          color: none ? AppColors.muted : const Color(0xFF8A5300))),
                ),
        ),
      ],
    );
  }
}
