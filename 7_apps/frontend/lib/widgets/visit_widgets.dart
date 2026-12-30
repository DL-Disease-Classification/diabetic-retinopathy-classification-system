import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Scans made on the same day by the same doctor, usually one for each eye.
/// Only a way to show them: in the database every scan stays on its own.
class Visit {
  final List<ScanResult> scans; // right eye first, newest first for each eye
  const Visit(this.scans);

  DateTime get date => scans.first.date;
  String get doctorId => scans.first.doctorId ?? '';
  String get doctorName => scans.first.doctorName ?? '';

  /// [scans] newest first, as they come from Firestore.
  static List<Visit> group(List<ScanResult> scans) {
    final groups = <String, List<ScanResult>>{};
    for (final x in scans) {
      final d = x.date;
      final key = '${d.year}-${d.month}-${d.day}|${x.doctorId ?? ''}';
      groups.putIfAbsent(key, () => []).add(x);
    }
    return [
      for (final g in groups.values)
        Visit([
          ...g.where((x) => x.eye == Eye.right),
          ...g.where((x) => x.eye == Eye.left),
        ]),
    ];
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _visitCount(S s, int n) => s
    .t(n == 1
        ? 'visits_1'
        : n == 2
            ? 'visits_2'
            : (n <= 10 ? 'visits_few' : 'visits_n'))
    .replaceAll('{n}', '$n');

/// "Your eyes now": the latest result of each eye and the one before it.
class EyesNowCard extends StatelessWidget {
  final List<ScanResult> scans; // newest first
  final void Function(ScanResult) onOpen;
  const EyesNowCard({super.key, required this.scans, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.t('eyes_now'),
              style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _eye(context, Eye.right)),
                const SizedBox(width: 10),
                Expanded(child: _eye(context, Eye.left)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _eye(BuildContext context, Eye eye) {
    final s = S.of(context);
    final list = scans.where((x) => x.eye == eye).toList();
    final last = list.isEmpty ? null : list.first;
    // A second photo on the same day is a retake, not an earlier result
    final before =
        last == null ? null : list.where((x) => !_sameDay(x.date, last.date)).firstOrNull;
    const small = TextStyle(fontSize: AppText.caption, color: AppColors.muted);

    return Material(
      color: last?.severity.soft ?? AppColors.background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: last == null ? null : () => onOpen(last),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.t(eye == Eye.right ? 'right_eye' : 'left_eye'),
                  style: const TextStyle(fontSize: AppText.small, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              if (last == null)
                Text(s.t('eye_not_checked'), style: small)
              else ...[
                Text(s.t(last.severity.shortKey),
                    style: TextStyle(
                        fontSize: AppText.title,
                        fontWeight: FontWeight.w800,
                        color: last.severity.ink)),
                const SizedBox(height: 4),
                SeverityBar(grade: last.grade),
                const SizedBox(height: 6),
                Text(formatDate(last.date, s.isArabic), style: small),
                Text(
                    before == null
                        ? s.t('eye_first')
                        : before.grade == last.grade
                            ? s.t('eye_same')
                            : s
                                .t('eye_before')
                                .replaceAll('{grade}', s.t(before.severity.shortKey)),
                    style: small),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The visits, newest first. Only the latest ones are open: older ones are
/// folded by year. A filter by doctor or grade shows every match, unfolded.
class VisitHistory extends StatefulWidget {
  final List<ScanResult> scans; // newest first
  final void Function(ScanResult) onOpen;
  const VisitHistory({super.key, required this.scans, required this.onOpen});

  @override
  State<VisitHistory> createState() => _VisitHistoryState();
}

class _VisitHistoryState extends State<VisitHistory> {
  static const _recent = 3; // visits always open

  String doctor = ''; // '' = all
  int grade = -1; // -1 = all
  final openYears = <int>{};

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final visits = Visit.group(widget.scans);

    final doctors = {
      for (final v in visits)
        if (v.doctorId.isNotEmpty) v.doctorId: v.doctorName,
    };
    final grades = {for (final x in widget.scans) x.grade}.toList()..sort();

    // The picked one may be gone after a scan was deleted
    final byDoctor = doctors.containsKey(doctor) ? doctor : '';
    final byGrade = grades.contains(grade) ? grade : -1;
    final filtered = byDoctor.isNotEmpty || byGrade >= 0;

    final shown = [
      for (final v in visits)
        if ((byDoctor.isEmpty || v.doctorId == byDoctor) &&
            (byGrade < 0 || v.scans.any((x) => x.grade == byGrade)))
          v,
    ];
    final open = filtered ? shown : shown.take(_recent).toList();
    final years = <int, List<Visit>>{};
    for (final v in shown.skip(open.length)) {
      years.putIfAbsent(v.date.year, () => []).add(v);
    }

    String doctorLabel(String id) => s.t('by_doctor').replaceAll('{name}', doctors[id] ?? '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Nothing to filter in a short list
        if (visits.length > _recent && (doctors.length > 1 || grades.length > 1)) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (doctors.length > 1)
                _FilterMenu<String>(
                  label: byDoctor.isEmpty ? s.t('all_doctors') : doctorLabel(byDoctor),
                  value: byDoctor,
                  options: {
                    '': s.t('all_doctors'),
                    for (final id in doctors.keys) id: doctorLabel(id),
                  },
                  active: byDoctor.isNotEmpty,
                  onPick: (v) => setState(() => doctor = v),
                ),
              if (grades.length > 1)
                _FilterMenu<int>(
                  label: byGrade < 0 ? s.t('all_grades') : s.t(Severity.of(byGrade).shortKey),
                  value: byGrade,
                  options: {
                    -1: s.t('all_grades'),
                    for (final g in grades) g: s.t(Severity.of(g).shortKey),
                  },
                  active: byGrade >= 0,
                  onPick: (v) => setState(() => grade = v),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (filtered) ...[
          Text(shown.isEmpty ? s.t('visits_none') : _visitCount(s, shown.length),
              style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          const SizedBox(height: 8),
        ],
        for (final v in open) _card(v),
        for (final MapEntry(key: year, value: list) in years.entries) ...[
          _YearRow(
            title: open.any((v) => v.date.year == year)
                ? s.t('rest_of_year').replaceAll('{year}', '$year')
                : '$year',
            count: _visitCount(s, list.length),
            open: openYears.contains(year),
            onTap: () => setState(() =>
                openYears.contains(year) ? openYears.remove(year) : openYears.add(year)),
          ),
          const SizedBox(height: 10),
          if (openYears.contains(year))
            for (final v in list) _card(v),
        ],
      ],
    );
  }

  Widget _card(Visit v) => Padding(
        key: ValueKey('${v.date.toIso8601String()}|${v.doctorId}'),
        padding: const EdgeInsets.only(bottom: 10),
        child: _VisitCard(visit: v, onOpen: widget.onOpen),
      );
}

/// One visit: the date and doctor, then a button for each eye's report.
class _VisitCard extends StatelessWidget {
  final Visit visit;
  final void Function(ScanResult) onOpen;
  const _VisitCard({required this.visit, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scans = visit.scans;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(formatDate(visit.date, s.isArabic),
              style: const TextStyle(fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
          if (visit.doctorName.isNotEmpty)
            Text(s.t('by_doctor').replaceAll('{name}', visit.doctorName),
                style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          for (var i = 0; i < scans.length; i += 2) ...[
            const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _eye(context, scans[i])),
                  if (i + 1 < scans.length) ...[
                    const SizedBox(width: 8),
                    Expanded(child: _eye(context, scans[i + 1])),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _eye(BuildContext context, ScanResult scan) {
    final s = S.of(context);
    final eye = s.t(scan.eye == Eye.right ? 'right' : 'left');
    // The same eye twice in one visit: the time tells them apart
    final retake = visit.scans.where((x) => x.eye == scan.eye).length > 1;
    return Material(
      color: const Color(0xFFF1F6F8),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => onOpen(scan),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                Text(
                    retake
                        ? '$eye · ${TimeOfDay.fromDateTime(scan.date).format(context)}'
                        : eye,
                    style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
                SeverityChip(grade: scan.grade),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "2025 · 5 visits", tap to open or close.
class _YearRow extends StatelessWidget {
  final String title;
  final String count;
  final bool open;
  final VoidCallback onTap;
  const _YearRow(
      {required this.title, required this.count, required this.open, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        expanded: open,
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.inputBorder),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
                  ),
                  Text(count,
                      style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                  const SizedBox(width: 6),
                  Icon(open ? Icons.expand_less : Icons.expand_more, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Rounded button that opens a short menu of choices.
class _FilterMenu<T> extends StatelessWidget {
  final String label;
  final T value;
  final Map<T, String> options;
  final bool active;
  final void Function(T) onPick;
  const _FilterMenu({
    required this.label,
    required this.value,
    required this.options,
    required this.active,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? Colors.white : AppColors.ink;
    return PopupMenuButton<T>(
      initialValue: value,
      tooltip: label,
      position: PopupMenuPosition.under,
      borderRadius: BorderRadius.circular(999),
      onSelected: onPick,
      itemBuilder: (_) => [
        for (final MapEntry(:key, value: text) in options.entries)
          PopupMenuItem<T>(value: key, child: Text(text)),
      ],
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 9, 10, 9),
        decoration: ShapeDecoration(
          color: active ? AppColors.primary : Colors.white,
          shape: StadiumBorder(
              side: BorderSide(color: active ? AppColors.primary : AppColors.inputBorder)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: AppText.body, fontWeight: FontWeight.w600, color: color)),
            const SizedBox(width: 4),
            Icon(Icons.expand_more, size: 20, color: color),
          ],
        ),
      ),
    );
  }
}

/// Doctor's page: the grade of each eye over time. Hidden until one eye was
/// examined on two different days.
class GradeTrendCard extends StatelessWidget {
  final List<ScanResult> scans; // newest first
  const GradeTrendCard({super.key, required this.scans});

  static const _right = AppColors.primary;
  static const _left = Color(0xFF8B3A78);

  /// Oldest first, only the latest scan of each day.
  List<ScanResult> _of(Eye eye) {
    final out = <ScanResult>[];
    for (final x in scans.where((x) => x.eye == eye)) {
      if (out.isEmpty || !_sameDay(out.last.date, x.date)) out.add(x);
    }
    return out.reversed.toList();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final right = _of(Eye.right);
    final left = _of(Eye.left);
    if (right.length < 2 && left.length < 2) return const SizedBox.shrink();
    final from = scans.last.date;
    final to = scans.first.date;

    Widget legend(Color color, String key, bool dashed) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(size: const Size(28, 10), painter: _LegendPainter(color, dashed)),
            const SizedBox(width: 6),
            Text(s.t(key), style: const TextStyle(fontSize: AppText.small)),
          ],
        );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.t('grade_trend'),
              style: const TextStyle(fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SizedBox(
            height: 150,
            child: CustomPaint(
              painter: _TrendPainter(
                right: right,
                left: left,
                from: from,
                to: to,
                startLabel: formatDate(from, s.isArabic),
                endLabel: formatDate(to, s.isArabic),
                rtl: s.isArabic,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 20,
            children: [
              legend(_right, 'right', false),
              legend(_left, 'left', true),
            ],
          ),
        ],
      ),
    );
  }
}

/// The left eye is dashed with square dots, so color isn't the only difference.
void _dot(Canvas canvas, Offset p, Color color, bool square) {
  final paint = Paint()..color = color;
  if (square) {
    canvas.drawRect(Rect.fromCenter(center: p, width: 8, height: 8), paint);
  } else {
    canvas.drawCircle(p, 4.5, paint);
  }
}

void _segment(Canvas canvas, Offset a, Offset b, Color color, bool dashed) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 2.5;
  if (!dashed) {
    canvas.drawLine(a, b, paint);
    return;
  }
  final length = (b - a).distance;
  if (length == 0) return;
  final step = (b - a) / length;
  for (var d = 0.0; d < length; d += 9) {
    canvas.drawLine(a + step * d, a + step * math.min(d + 5, length), paint);
  }
}

class _LegendPainter extends CustomPainter {
  final Color color;
  final bool dashed;
  const _LegendPainter(this.color, this.dashed);

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    _segment(canvas, Offset(0, y), Offset(size.width, y), color, dashed);
    _dot(canvas, Offset(size.width / 2, y), color, dashed);
  }

  @override
  bool shouldRepaint(_LegendPainter old) => old.color != color;
}

class _TrendPainter extends CustomPainter {
  final List<ScanResult> right, left; // oldest first
  final DateTime from, to;
  final String startLabel, endLabel;
  final bool rtl;
  const _TrendPainter({
    required this.right,
    required this.left,
    required this.from,
    required this.to,
    required this.startLabel,
    required this.endLabel,
    required this.rtl,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const start = 24.0, end = 10.0, top = 10.0, bottom = 26.0;
    final w = size.width - start - end;
    final h = size.height - top - bottom;
    final span = math.max(1, to.difference(from).inMinutes);
    double x(DateTime t) => start + w * (t.difference(from).inMinutes / span).clamp(0.0, 1.0);
    double y(int g) => top + h * (1 - g / 4);

    final grid = Paint()..color = AppColors.border;
    for (var g = 0; g <= 4; g++) {
      canvas.drawLine(Offset(start, y(g)), Offset(start + w, y(g)), grid);
      final label = _text('$g', false);
      label.paint(canvas, Offset(4, y(g) - label.height / 2));
    }
    // Time runs from left to right, as on the other charts
    final a = _text(startLabel, rtl);
    a.paint(canvas, Offset(start, size.height - a.height));
    final b = _text(endLabel, rtl);
    b.paint(canvas, Offset(start + w - b.width, size.height - b.height));

    void line(List<ScanResult> list, Color color, bool dashed, double shift) {
      // Shifted a little, so two eyes with the same grade both show
      final points = [for (final r in list) Offset(x(r.date), y(r.grade) + shift)];
      for (var i = 1; i < points.length; i++) {
        _segment(canvas, points[i - 1], points[i], color, dashed);
      }
      for (final p in points) {
        _dot(canvas, p, color, dashed);
      }
    }

    line(right, GradeTrendCard._right, false, -3);
    line(left, GradeTrendCard._left, true, 3);
  }

  TextPainter _text(String t, bool rtl) => TextPainter(
        text: TextSpan(
            text: t, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      )..layout();

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.right != right || old.left != left || old.rtl != rtl;
}
