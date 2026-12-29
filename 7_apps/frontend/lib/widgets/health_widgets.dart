import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/glucose_reading.dart';
import '../models/health_reading.dart';
import '../screens/health_screen.dart';
import '../services/health_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'glucose_widgets.dart';

IconData healthIcon(HealthKind k) =>
    k == HealthKind.a1c ? Icons.science_outlined : Icons.favorite_border;

SectionStyle healthStyle(HealthKind k) =>
    k == HealthKind.a1c ? SectionStyle.a1c : SectionStyle.pressure;

/// Reads a typed number. Accepts Arabic digits and "7,2" / "7٫2" / "7.2%".
double? parseNumber(String raw) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final c in raw.trim().split('')) {
    final i = arabic.indexOf(c);
    b.write(i >= 0 ? '$i' : (c == ',' || c == '٫' ? '.' : c));
  }
  return double.tryParse(b.toString().replaceAll(RegExp(r'[%٪\s]'), ''));
}

/// Two small cards side by side: blood pressure and HbA1c, each with the
/// newest value. Used on the patient's home and on the doctor's patient page
/// ([patientName] set = read-only).
class HealthTiles extends StatefulWidget {
  final String patientId;
  final String? patientName;
  const HealthTiles({super.key, required this.patientId, this.patientName});

  @override
  State<HealthTiles> createState() => _HealthTilesState();
}

class _HealthTilesState extends State<HealthTiles> {
  late final stream = HealthService.watch(widget.patientId);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<HealthReading>>(
      stream: stream,
      builder: (context, snap) {
        final list = snap.data ?? const <HealthReading>[];
        HealthReading? newest(HealthKind k) =>
            list.where((r) => r.kind == k).firstOrNull;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, k) in const [HealthKind.pressure, HealthKind.a1c].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _Tile(
                    kind: k,
                    last: newest(k),
                    readOnly: widget.patientName != null,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => HealthScreen(
                            patientId: widget.patientId,
                            kind: k,
                            patientName: widget.patientName))),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final HealthKind kind;
  final HealthReading? last;
  final bool readOnly;
  final VoidCallback onTap;
  const _Tile(
      {required this.kind, required this.last, required this.readOnly, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final r = last;
    return Material(
      color: Colors.white,
      elevation: AppTheme.elevation,
      shadowColor: AppTheme.shadow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionIcon(healthIcon(kind), healthStyle(kind)),
              const SizedBox(height: 8),
              Text(s.t('h_${kind.name}'),
                  style: const TextStyle(
                      fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              if (r == null)
                Text(s.t(readOnly ? 'g_empty' : 'h_add_first'),
                    style: const TextStyle(fontSize: AppText.small, color: AppColors.muted))
              else ...[
                Text(r.text,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        fontSize: AppText.headline,
                        fontWeight: FontWeight.w700,
                        color: r.status.ink)),
                Text(s.t(r.status.key),
                    style: TextStyle(fontSize: AppText.small, color: r.status.ink)),
                Text(formatDate(r.at, s.isArabic),
                    style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Line chart over time, left to right. HbA1c has one line, blood pressure
/// two (upper and lower). The dashed lines are the general targets.
class HealthChart extends StatelessWidget {
  final HealthKind kind;
  final List<HealthReading> readings; // any order, at least two
  const HealthChart({super.key, required this.kind, required this.readings});

  @override
  Widget build(BuildContext context) {
    final ar = S.of(context).isArabic;
    final list = [...readings]..sort((a, b) => a.at.compareTo(b.at));
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: 190,
        width: double.infinity,
        child: CustomPaint(
          painter: _HealthPainter(
            kind: kind,
            list: list,
            startLabel: formatDate(list.first.at, ar),
            endLabel: formatDate(list.last.at, ar),
            rtl: ar,
          ),
        ),
      ),
    );
  }
}

class _HealthPainter extends CustomPainter {
  final HealthKind kind;
  final List<HealthReading> list; // oldest first
  final String startLabel, endLabel;
  final bool rtl;
  _HealthPainter(
      {required this.kind,
      required this.list,
      required this.startLabel,
      required this.endLabel,
      required this.rtl});

  static const _left = 34.0, _bottom = 24.0, _top = 10.0, _right = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    final a1c = kind == HealthKind.a1c;
    final goals = a1c
        ? [HealthLimits.a1cGoal]
        : [HealthLimits.sysGoal.toDouble(), HealthLimits.diaGoal.toDouble()];
    final values = [
      for (final r in list) ...[r.value, if (r.value2 != null) r.value2!],
      ...goals,
    ];
    final pad = a1c ? 1.0 : 15.0;
    final yMin = values.reduce(math.min) - pad;
    final yMax = values.reduce(math.max) + pad;
    final w = size.width - _left - _right;
    final h = size.height - _top - _bottom;
    final from = list.first.at;
    final span = math.max(1, list.last.at.difference(from).inMinutes);

    double y(double v) => _top + h * (1 - (v - yMin) / (yMax - yMin));
    double x(DateTime t) => _left + w * t.difference(from).inMinutes / span;

    // Target lines, dashed, with their number
    final goalPaint = Paint()
      ..color = const Color(0xFF1F7A4D)
      ..strokeWidth = 1.2;
    for (final g in goals) {
      for (var dx = _left; dx < _left + w; dx += 9) {
        canvas.drawLine(
            Offset(dx, y(g)), Offset(math.min(dx + 5, _left + w), y(g)), goalPaint);
      }
      _text(a1c ? '${g.round()}%' : '${g.round()}', const Color(0xFF1F7A4D))
          .paint(canvas, Offset(0, y(g) - 8));
    }
    canvas.drawLine(
        Offset(_left, _top + h),
        Offset(_left + w, _top + h),
        Paint()
          ..color = const Color(0xFFCBD5DD)
          ..strokeWidth = 1);
    _text(startLabel, AppColors.muted).paint(canvas, Offset(_left, _top + h + 5));
    final end = _text(endLabel, AppColors.muted);
    end.paint(canvas, Offset(_left + w - end.width, _top + h + 5));

    void series(double? Function(HealthReading) pick, Color color) {
      final points = [
        for (final r in list)
          if (pick(r) != null) (Offset(x(r.at), y(pick(r)!)), r.status.dot),
      ];
      final path = Path();
      for (final (i, p) in points.indexed) {
        i == 0 ? path.moveTo(p.$1.dx, p.$1.dy) : path.lineTo(p.$1.dx, p.$1.dy);
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round);
      for (final p in points) {
        canvas.drawCircle(p.$1, 5, Paint()..color = Colors.white);
        canvas.drawCircle(p.$1, 4, Paint()..color = p.$2);
      }
    }

    series((r) => r.value, const Color(0x990B6E8A));
    series((r) => r.value2, const Color(0x997A8B99));
  }

  TextPainter _text(String t, Color c) => TextPainter(
        text: TextSpan(text: t, style: TextStyle(fontSize: 12, color: c)),
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      )..layout();

  @override
  bool shouldRepaint(covariant _HealthPainter old) => old.list != list || old.kind != kind;
}

/// Opens the "add" sheet for HbA1c or blood pressure, saves, and warns when
/// the pressure is dangerously high.
Future<void> showAddHealth(BuildContext context, String pid, HealthKind kind) async {
  final s = S.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final r = await showModalBottomSheet<HealthReading>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _AddHealthSheet(kind: kind),
  );
  if (r == null) return;
  // Not waited for: it shows right away, also without internet
  HealthService.add(pid, r).then((_) {}, onError: (Object _) {
    messenger.showSnackBar(SnackBar(content: Text(s.t('h_failed'))));
  });

  if (kind == HealthKind.pressure && r.status == GlucoseStatus.veryHigh && context.mounted) {
    // Fixed, pre-written safety text (to be reviewed by the medical advisor).
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, size: 36, color: r.status.ink),
        title: Text(s.t('h_warn_title')),
        content: Text(s.t('h_warn_body'), style: const TextStyle(height: 1.5)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(), child: Text(s.t('ok'))),
        ],
      ),
    );
  }
}

class _AddHealthSheet extends StatefulWidget {
  final HealthKind kind;
  const _AddHealthSheet({required this.kind});

  @override
  State<_AddHealthSheet> createState() => _AddHealthSheetState();
}

class _AddHealthSheetState extends State<_AddHealthSheet> {
  final first = TextEditingController();
  final second = TextEditingController();
  DateTime at = DateTime.now();
  String? errorKey;

  bool get a1c => widget.kind == HealthKind.a1c;

  @override
  void dispose() {
    first.dispose();
    second.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: at,
      firstDate: DateTime(now.year - 5, now.month, now.day), // old lab papers
      lastDate: now,
    );
    if (date == null || !mounted) return;
    var time = TimeOfDay.fromDateTime(at);
    if (!a1c) {
      // The hour matters for blood pressure, not for a lab test
      time = await showTimePicker(context: context, initialTime: time) ?? time;
      if (!mounted) return;
    }
    final picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() => at = picked.isAfter(DateTime.now()) ? DateTime.now() : picked);
  }

  void _save() {
    final v = parseNumber(first.text);
    final v2 = a1c ? null : parseNumber(second.text);
    final ok = a1c
        ? v != null && v >= HealthLimits.a1cMin && v <= HealthLimits.a1cMax
        : v != null &&
            v2 != null &&
            v >= HealthLimits.sysMin &&
            v <= HealthLimits.sysMax &&
            v2 >= HealthLimits.diaMin &&
            v2 <= HealthLimits.diaMax &&
            v > v2;
    if (!ok) {
      setState(() => errorKey = a1c ? 'h_a1c_invalid' : 'h_pressure_invalid');
      return;
    }
    Navigator.of(context)
        .pop(HealthReading(id: '', kind: widget.kind, value: v, value2: v2, at: at));
  }

  Widget _field(TextEditingController c, String hint, {String? label, bool focus = false}) =>
      TextField(
        controller: c,
        autofocus: focus,
        keyboardType: TextInputType.numberWithOptions(decimal: a1c),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700),
        decoration: InputDecoration(hintText: hint, helperText: label),
        onSubmitted: (_) => c == first && !a1c ? FocusScope.of(context).nextFocus() : _save(),
      );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final date = formatDate(at, s.isArabic);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.t('h_${widget.kind.name}'),
                style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(s.t('h_${widget.kind.name}_how'),
                style: const TextStyle(
                    fontSize: AppText.small, height: 1.4, color: AppColors.muted)),
            const SizedBox(height: 16),
            if (a1c)
              _field(first, '7.2', focus: true)
            else
              // Written like on the device: upper / lower
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _field(first, '120', label: s.t('h_upper'), focus: true)),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      child: Text('/', style: TextStyle(fontSize: 30, color: AppColors.muted)),
                    ),
                    Expanded(child: _field(second, '80', label: s.t('h_lower'))),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(a1c ? date : '$date · ${formatTime(context, at)}'),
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
