import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/glucose_reading.dart';
import '../models/health_reading.dart';
import '../services/glucose_service.dart';
import '../services/health_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/glucose_widgets.dart';
import '../widgets/health_widgets.dart';

/// HbA1c or blood pressure: chart, explanation and every reading.
///
/// Patient ([patientName] == null): can add and delete.
/// Doctor  ([patientName] != null): read-only.
class HealthScreen extends StatefulWidget {
  final String patientId;
  final HealthKind kind;
  final String? patientName;
  const HealthScreen(
      {super.key, required this.patientId, required this.kind, this.patientName});

  bool get isDoctor => patientName != null;

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  late final stream = HealthService.watch(widget.patientId);

  Future<void> _delete(HealthReading r) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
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
    if (ok != true) return;
    try {
      await HealthService.delete(widget.patientId, r.id);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('auth_err_generic'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final name = widget.kind.name;
    return Scaffold(
      floatingActionButton: widget.isDoctor
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: () => showAddHealth(context, widget.patientId, widget.kind),
              icon: const Icon(Icons.add),
              label: Text(s.t('h_add')),
            ),
      body: SafeArea(
        child: StreamBuilder<List<HealthReading>>(
          stream: stream,
          builder: (context, snap) {
            final list = [
              for (final r in snap.data ?? const <HealthReading>[])
                if (r.kind == widget.kind) r,
            ];
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                Row(
                  children: [
                    const BackSquareButton(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(s.t('h_$name'),
                          style: const TextStyle(
                              fontSize: AppText.title, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (widget.isDoctor) ...[
                  PatientBanner(name: widget.patientName!),
                  const SizedBox(height: 16),
                ],
                if (snap.hasError)
                  Text(s.t('auth_err_generic'), style: const TextStyle(color: AppColors.danger))
                else if (!snap.hasData)
                  const SkeletonList(count: 3)
                else ...[
                  if (list.length > 1) ...[
                    Container(
                      padding: const EdgeInsets.fromLTRB(8, 14, 12, 8),
                      decoration: AppTheme.card(radius: 16),
                      child: HealthChart(kind: widget.kind, readings: list),
                    ),
                    const SizedBox(height: 8),
                    Text(s.t('h_${name}_goal'),
                        style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                    const SizedBox(height: 16),
                  ],
                  if (widget.kind == HealthKind.a1c && list.isNotEmpty)
                    _CompareWithLog(patientId: widget.patientId, latest: list.first),
                  if (!widget.isDoctor) ...[
                    _About(title: s.t('h_what'), body: s.t('h_${name}_about')),
                    const SizedBox(height: 16),
                  ],
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(s.t('g_empty'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.muted)),
                    )
                  else
                    for (final r in list)
                      _ReadingRow(
                          key: ValueKey(r.id),
                          reading: r,
                          onDelete: widget.isDoctor ? null : () => _delete(r)),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _About extends StatelessWidget {
  final String title;
  final String body;
  const _About({required this.title, required this.body});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: AppColors.primarySoft, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(body, style: const TextStyle(fontSize: AppText.body, height: 1.5)),
          ],
        ),
      );
}

class _ReadingRow extends StatelessWidget {
  final HealthReading reading;
  final VoidCallback? onDelete;
  const _ReadingRow({super.key, required this.reading, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final r = reading;
    final date = formatDate(r.at, s.isArabic);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 10),
      decoration: AppTheme.card(radius: 14),
      child: Row(
        children: [
          Container(
            width: 88,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration:
                BoxDecoration(color: r.status.soft, borderRadius: BorderRadius.circular(10)),
            child: Text(r.text,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    fontSize: AppText.subtitle,
                    fontWeight: FontWeight.w700,
                    color: r.status.ink)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    r.kind == HealthKind.a1c ? date : '$date · ${formatTime(context, r.at)}',
                    style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(s.t(r.status.key),
                    style: TextStyle(fontSize: AppText.small, color: r.status.ink)),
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

/// Puts the lab result next to the patient's own readings of the last three
/// months. A lab average far above them means highs that were never measured.
class _CompareWithLog extends StatefulWidget {
  final String patientId;
  final HealthReading latest;
  const _CompareWithLog({required this.patientId, required this.latest});

  @override
  State<_CompareWithLog> createState() => _CompareWithLogState();
}

class _CompareWithLogState extends State<_CompareWithLog> {
  static const _minReadings = 5; // fewer say nothing about three months
  static const _bigGap = 30; // mg/dL

  late final stream = GlucoseService.watch(widget.patientId, days: 90);

  @override
  Widget build(BuildContext context) {
    // Only a recent result covers the same months as the log
    if (DateTime.now().difference(widget.latest.at).inDays > 45) return const SizedBox.shrink();
    final s = S.of(context);
    return StreamBuilder<List<GlucoseReading>>(
      stream: stream,
      builder: (context, snap) {
        final log = snap.data ?? const <GlucoseReading>[];
        if (log.length < _minReadings) return const SizedBox.shrink();
        final mine = (log.fold<int>(0, (a, r) => a + r.value) / log.length).round();
        final lab = HealthLimits.averageFor(widget.latest.value);

        Widget line(String key, int v) => Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(child: Text(s.t(key))),
                  Text('$v mg/dL',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            );

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.card(radius: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.t('h_compare'),
                  style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
              line('h_compare_mine', mine),
              line('h_compare_lab', lab),
              const SizedBox(height: 10),
              Text(s.t(lab - mine >= _bigGap ? 'h_compare_gap' : 'h_compare_ok'),
                  style: TextStyle(
                      height: 1.45,
                      color: lab - mine >= _bigGap
                          ? GlucoseStatus.high.ink
                          : AppColors.muted)),
            ],
          ),
        );
      },
    );
  }
}
