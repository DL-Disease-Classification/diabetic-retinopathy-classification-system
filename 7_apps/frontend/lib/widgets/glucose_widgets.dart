import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/glucose_reading.dart';
import '../services/glucose_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// "14:30" / "2:30 PM" depending on the phone's settings.
String formatTime(BuildContext context, DateTime t) =>
    MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(t));

/// Small colored label: "Normal", "High"...
class GlucoseStatusChip extends StatelessWidget {
  final GlucoseStatus status;
  const GlucoseStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration:
            BoxDecoration(color: status.soft, borderRadius: BorderRadius.circular(20)),
        child: Text(S.of(context).t(status.key),
            style: TextStyle(
                fontSize: AppText.small, fontWeight: FontWeight.w600, color: status.ink)),
      );
}

/// Low, normal, high, very high: the reading's part is taller and stronger.
/// The chip next to the number says the same in words.
class _RangeBar extends StatelessWidget {
  final GlucoseStatus status;
  const _RangeBar({required this.status});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final st in const [
            GlucoseStatus.low,
            GlucoseStatus.normal,
            GlucoseStatus.high,
            GlucoseStatus.veryHigh,
          ])
            Expanded(
              flex: st == GlucoseStatus.normal ? 3 : 2,
              child: Container(
                height: st == status ? 16 : 9,
                margin: const EdgeInsetsDirectional.only(end: 4),
                decoration: BoxDecoration(
                  color: st == status ? st.dot : st.dot.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
        ],
      );
}

/// Line chart of readings over time, with the target band shaded green.
/// Time always runs left → right (also in Arabic), like most medical charts.
class GlucoseChart extends StatelessWidget {
  final List<GlucoseReading> readings; // any order
  final int days;
  const GlucoseChart({super.key, required this.readings, required this.days});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: 200,
        child: CustomPaint(
          painter: _GlucosePainter(
            readings: [...readings]..sort((a, b) => a.at.compareTo(b.at)),
            from: DateTime.now().subtract(Duration(days: days)),
            to: DateTime.now(),
            startLabel: formatDate(DateTime.now().subtract(Duration(days: days)), s.isArabic),
            endLabel: s.t('today'),
            rtl: s.isArabic,
          ),
        ),
      ),
    );
  }
}

class _GlucosePainter extends CustomPainter {
  final List<GlucoseReading> readings;
  final DateTime from, to;
  final String startLabel, endLabel;
  final bool rtl;
  _GlucosePainter({
    required this.rtl,
    required this.readings,
    required this.from,
    required this.to,
    required this.startLabel,
    required this.endLabel,
  });

  static const _left = 34.0, _bottom = 24.0, _top = 8.0, _right = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = readings.fold<int>(0, (m, r) => math.max(m, r.value));
    final yMin = 40.0;
    final yMax = math.max(300, maxVal + 20).toDouble();
    final w = size.width - _left - _right;
    final h = size.height - _top - _bottom;
    final span = to.difference(from).inMinutes.toDouble();

    double y(num v) => _top + h * (1 - (v - yMin) / (yMax - yMin));
    double x(DateTime t) =>
        _left + w * (t.difference(from).inMinutes.clamp(0, span) / span);

    // Target band (70–180)
    canvas.drawRect(
      Rect.fromLTRB(_left, y(GlucoseRanges.afterMealHigh), _left + w, y(GlucoseRanges.low)),
      Paint()..color = const Color(0xFFE6F4EC),
    );

    // Reference lines + labels
    final grid = Paint()
      ..color = const Color(0xFFCBD5DD)
      ..strokeWidth = 1;
    for (final v in [GlucoseRanges.low, GlucoseRanges.afterMealHigh, GlucoseRanges.veryHigh]) {
      canvas.drawLine(Offset(_left, y(v)), Offset(_left + w, y(v)), grid);
      _text(canvas, '$v', Offset(0, y(v) - 8), 12, const Color(0xFF4A5866));
    }
    canvas.drawLine(Offset(_left, _top + h), Offset(_left + w, _top + h), grid);

    // Date labels (RTL-aware so Arabic words aren't cut)
    final start = _painter(startLabel, 12, const Color(0xFF4A5866), rtl: rtl);
    start.paint(canvas, Offset(_left, _top + h + 5));
    final end = _painter(endLabel, 12, const Color(0xFF4A5866), rtl: rtl);
    end.paint(canvas, Offset(_left + w - end.width, _top + h + 5));

    if (readings.isEmpty) return;

    // Line
    final path = Path();
    for (var i = 0; i < readings.length; i++) {
      final p = Offset(x(readings[i].at), y(readings[i].value.clamp(yMin, yMax)));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.primary.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    // Dots, colored by status
    for (final r in readings) {
      final p = Offset(x(r.at), y(r.value.clamp(yMin, yMax)));
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      canvas.drawCircle(p, 4, Paint()..color = r.status.dot);
    }
  }

  TextPainter _painter(String t, double size, Color c, {bool rtl = false}) => TextPainter(
        text: TextSpan(text: t, style: TextStyle(fontSize: size, color: c)),
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      )..layout();

  void _text(Canvas canvas, String t, Offset o, double size, Color c) =>
      _painter(t, size, c).paint(canvas, o);

  @override
  bool shouldRepaint(covariant _GlucosePainter old) =>
      old.readings != readings || old.from != from;
}

/// Opens the "add reading" sheet; afterwards warns about very low / very high values.
Future<void> showAddGlucose(BuildContext context, String pid) async {
  final s = S.of(context);
  final r = await showModalBottomSheet<GlucoseReading>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => const _AddGlucoseSheet(),
  );
  if (r == null || !context.mounted) return;
  GlucoseService.add(pid, r);

  final warnKey = r.value < GlucoseRanges.low
      ? 'g_warn_low'
      : (r.value >= GlucoseRanges.urgentHigh ? 'g_warn_high' : null);
  if (warnKey == null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.t('g_saved'))));
    return;
  }
  // Fixed, pre-written safety text (to be reviewed by the medical advisor).
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, size: 36, color: r.status.ink),
      title: Text(s.t('${warnKey}_title')),
      content: Text(s.t('${warnKey}_body'), style: const TextStyle(height: 1.5)),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(), child: Text(s.t('ok'))),
      ],
    ),
  );
}

class _AddGlucoseSheet extends StatefulWidget {
  const _AddGlucoseSheet();

  @override
  State<_AddGlucoseSheet> createState() => _AddGlucoseSheetState();
}

class _AddGlucoseSheetState extends State<_AddGlucoseSheet> {
  final valueCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  GlucoseContext ctx = GlucoseContext.fasting;
  DateTime at = DateTime.now();
  String? errorKey;

  @override
  void dispose() {
    valueCtrl.dispose();
    noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: at,
      firstDate: DateTime.now().subtract(const Duration(days: 90)),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(at));
    if (time == null) return;
    final picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() => at = picked.isAfter(DateTime.now()) ? DateTime.now() : picked);
  }

  /// The typed number, null if it isn't one. Accepts Arabic digits too.
  int? get _value {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final text = valueCtrl.text
        .split('')
        .map((c) => arabic.contains(c) ? '${arabic.indexOf(c)}' : c)
        .join()
        .replaceAll(RegExp(r'\s'), '')
        .replaceAll(RegExp('[,٫]'), '.');
    final v = double.tryParse(text);
    return v == null || !v.isFinite ? null : v.round();
  }

  /// Told while typing. The extra digit isn't cut off: 1000 would silently
  /// become 100, a normal-looking reading that is wrong.
  bool get _tooHigh => (_value ?? 0) > GlucoseRanges.maxValue;

  void _save() {
    final v = _value;
    if (v == null || v < GlucoseRanges.minValue || v > GlucoseRanges.maxValue) {
      setState(() => errorKey = 'g_invalid');
      return;
    }
    Navigator.of(context).pop(GlucoseReading(
      id: '',
      value: v,
      context: ctx,
      at: at,
      note: noteCtrl.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final isNow = DateTime.now().difference(at).inMinutes < 2;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.t('g_add'),
                style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),

            // Big number field
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: valueCtrl,
                    autofocus: true,
                    onChanged: (_) => setState(() => errorKey = null),
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                        color: _tooHigh ? AppColors.danger : AppColors.ink),
                    decoration: const InputDecoration(hintText: '120'),
                  ),
                ),
                const SizedBox(width: 10),
                const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: Text('mg/dL',
                      style: TextStyle(fontSize: AppText.bodyLarge, color: AppColors.muted)),
                ),
              ],
            ),
            if (_tooHigh || errorKey != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(s.t(_tooHigh ? 'g_too_high' : errorKey!),
                    style: const TextStyle(
                        fontSize: AppText.body, height: 1.45, color: AppColors.danger)),
              ),
            ],
            const SizedBox(height: 18),

            // When was it taken?
            Text(s.t('g_when'),
                style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in GlucoseContext.values)
                  ChoiceChip(
                    label: Text(s.t('g_ctx_${c.name}')),
                    selected: ctx == c,
                    onSelected: (_) => setState(() => ctx = c),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // Date & time (defaults to now)
            OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule, size: 20),
              label: Text(isNow
                  ? s.t('g_now')
                  : '${formatDate(at, s.isArabic)} · ${formatTime(context, at)}'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: InputDecoration(hintText: s.t('g_note_hint')),
            ),
            const SizedBox(height: 18),
            ElevatedButton(onPressed: _tooHigh ? null : _save, child: Text(s.t('save'))),
          ],
        ),
      ),
    );
  }
}

/// Card with the latest reading + 7-day average. Used on the patient's home
/// and on the doctor's patient page. [onAdd] shows a "+" button (patient only).
class GlucoseSummaryCard extends StatelessWidget {
  final String patientId;
  final VoidCallback onOpen;
  final VoidCallback? onAdd;
  const GlucoseSummaryCard(
      {super.key, required this.patientId, required this.onOpen, this.onAdd});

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
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: StreamBuilder<List<GlucoseReading>>(
            stream: GlucoseService.watch(patientId, days: 7),
            builder: (context, snap) {
              final list = snap.data ?? [];
              final last = list.isEmpty ? null : list.first;
              final avg = list.isEmpty
                  ? null
                  : (list.fold<int>(0, (a, r) => a + r.value) / list.length).round();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SectionIcon(Icons.water_drop_outlined, SectionStyle.sugar),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(s.t('g_title'),
                            style: const TextStyle(
                                fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                      ),
                      if (onAdd != null)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              visualDensity: VisualDensity.compact),
                          onPressed: onAdd,
                          icon: const Icon(Icons.add, size: 18),
                          label: Text(s.t('g_reading')),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!snap.hasData)
                    const SizedBox(height: 48)
                  else if (last == null)
                    Text(s.t('g_empty'), style: const TextStyle(color: AppColors.muted))
                  else ...[
                    Row(
                      children: [
                        Text('${last.value}',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                                fontSize: 42,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                                color: last.status.ink)),
                        const SizedBox(width: 8),
                        const Text('mg/dL',
                            style: TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: GlucoseStatusChip(status: last.status),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _RangeBar(status: last.status),
                    const SizedBox(height: 10),
                    Text(
                      '${s.t('g_ctx_${last.context.name}')} · ${formatTime(context, last.at)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: AppText.small, color: AppColors.muted),
                    ),
                  ],
                  if (avg != null) ...[
                    const SizedBox(height: 2),
                    Text(s.t('g_avg7').replaceAll('{v}', '$avg'),
                        style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
