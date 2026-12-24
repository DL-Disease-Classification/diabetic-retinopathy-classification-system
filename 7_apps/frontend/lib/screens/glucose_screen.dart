import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/glucose_reading.dart';
import '../services/glucose_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/glucose_widgets.dart';

/// Full blood sugar log: summary, chart and every reading.
///
/// Patient ([patientName] == null): can add and delete readings.
/// Doctor  ([patientName] != null): read-only.
class GlucoseScreen extends StatefulWidget {
  final String patientId;
  final String? patientName;
  const GlucoseScreen({super.key, required this.patientId, this.patientName});

  bool get isDoctor => patientName != null;

  @override
  State<GlucoseScreen> createState() => _GlucoseScreenState();
}

class _GlucoseScreenState extends State<GlucoseScreen> {
  int days = 7;

  Future<void> _delete(GlucoseReading r) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.t('g_delete')),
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
    if (ok == true) await GlucoseService.delete(widget.patientId, r.id);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      floatingActionButton: widget.isDoctor
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: () => showAddGlucose(context, widget.patientId),
              icon: const Icon(Icons.add),
              label: Text(s.t('g_reading')),
            ),
      body: SafeArea(
        child: StreamBuilder<List<GlucoseReading>>(
          stream: GlucoseService.watch(widget.patientId, days: days),
          builder: (context, snap) {
            final list = snap.data ?? [];
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                Row(
                  children: [
                    const BackSquareButton(),
                    const SizedBox(width: 12),
                    Text(s.t('g_title'),
                        style: const TextStyle(
                            fontSize: AppText.title, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 16),
                if (widget.isDoctor) ...[
                  PatientBanner(name: widget.patientName!),
                  const SizedBox(height: 16),
                ],

                // Period
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 7, label: Text(s.t('g_7d'))),
                    ButtonSegment(value: 30, label: Text(s.t('g_30d'))),
                    ButtonSegment(value: 90, label: Text(s.t('g_90d'))),
                  ],
                  selected: {days},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setState(() => days = v.first),
                ),
                const SizedBox(height: 16),

                if (snap.hasError)
                  Text(s.t('auth_err_generic'), style: const TextStyle(color: AppColors.danger))
                else if (!snap.hasData)
                  const SkeletonList(count: 3)
                else ...[
                  _Summary(list: list),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.fromLTRB(8, 14, 12, 8),
                    decoration: AppTheme.card(radius: 16),
                    child: GlucoseChart(readings: list, days: days),
                  ),
                  const SizedBox(height: 8),
                  Text(s.t('g_band_hint'),
                      style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                  const SizedBox(height: 20),
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(s.t('g_empty'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.muted)),
                    )
                  else
                    ..._grouped(context, list),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  /// Readings grouped under a date heading.
  List<Widget> _grouped(BuildContext context, List<GlucoseReading> list) {
    final s = S.of(context);
    final out = <Widget>[];
    String? lastDay;
    var i = 0;
    for (final r in list) {
      final day = formatDate(r.at, s.isArabic);
      if (day != lastDay) {
        out.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Text(day,
              style: const TextStyle(fontSize: AppText.small, fontWeight: FontWeight.w700,
                  color: AppColors.muted)),
        ));
        lastDay = day;
      }
      out.add(FadeSlideIn(
        key: ValueKey(r.id),
        index: i++,
        child: _ReadingTile(
          reading: r,
          onDelete: widget.isDoctor ? null : () => _delete(r),
        ),
      ));
    }
    return out;
  }
}

class _Summary extends StatelessWidget {
  final List<GlucoseReading> list;
  const _Summary({required this.list});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final avg = list.isEmpty
        ? null
        : (list.fold<int>(0, (a, r) => a + r.value) / list.length).round();
    final inRange = list.isEmpty
        ? null
        : (100 * list.where((r) => r.status == GlucoseStatus.normal).length / list.length)
            .round();
    final lows = list.where((r) => r.status == GlucoseStatus.low).length;

    Widget box(String label, String value, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: AppTheme.card(radius: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        fontSize: AppText.headline, fontWeight: FontWeight.w700, color: color)),
                Text(label,
                    maxLines: 2,
                    style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
              ],
            ),
          ),
        );

    // IntrinsicHeight + stretch: all three cards get the height of the tallest
    return IntrinsicHeight(
      child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        box(s.t('g_average'), avg == null ? '–' : '$avg', AppColors.ink),
        const SizedBox(width: 8),
        box(s.t('g_in_range'), inRange == null ? '–' : '$inRange%', GlucoseStatus.normal.ink),
        const SizedBox(width: 8),
        box(s.t('g_lows'), '$lows', lows > 0 ? GlucoseStatus.low.ink : AppColors.ink),
      ],
    ));
  }
}

class _ReadingTile extends StatelessWidget {
  final GlucoseReading reading;
  final VoidCallback? onDelete;
  const _ReadingTile({required this.reading, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final r = reading;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 10),
      decoration: AppTheme.card(radius: 14),
      child: Row(
        children: [
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: r.status.soft, borderRadius: BorderRadius.circular(10)),
            child: Text('${r.value}',
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    fontSize: AppText.subtitle, fontWeight: FontWeight.w700, color: r.status.ink)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${s.t('g_ctx_${r.context.name}')} · ${formatTime(context, r.at)}',
                    style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(s.t(r.status.key),
                        style: TextStyle(fontSize: AppText.small, color: r.status.ink)),
                    if (r.note.isNotEmpty)
                      Expanded(
                        child: Text(' · ${r.note}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: AppText.small, color: AppColors.muted)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: s.t('g_delete'),
              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}
