import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/medicine.dart';
import '../services/health_service.dart';
import '../services/reminders.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/medicine_widgets.dart';
import '../widgets/reminders_card.dart';

/// The patient's medicines: add, change, delete.
class MedicinesScreen extends StatefulWidget {
  final String patientId;
  const MedicinesScreen({super.key, required this.patientId});

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  late final stream = HealthService.watchMedicines(widget.patientId);

  /// Doesn't wait for the server; shows a message if it refuses.
  Future<void> _run(Future<void> work, S s, ScaffoldMessengerState messenger) async {
    try {
      await work;
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('h_failed'))));
    }
  }

  Future<void> _open([Medicine? old]) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final m = await showMedicineSheet(context, old);
    if (m == null) return;
    _run(HealthService.saveMedicine(widget.patientId, m), s, messenger);
    if (old == null) Reminders.askOnce();
  }

  Future<void> _delete(Medicine m) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.t('med_delete').replaceAll('{name}', m.name)),
        content: Text(s.t('med_delete_body')),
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
    if (ok == true) _run(HealthService.deleteMedicine(widget.patientId, m.id), s, messenger);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: Text(s.t('med_add')),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Medicine>>(
          stream: stream,
          builder: (context, snap) {
            final list = snap.data ?? const <Medicine>[];
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                Row(
                  children: [
                    const BackSquareButton(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(s.t('med_title'),
                          style: const TextStyle(
                              fontSize: AppText.title, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(s.t('med_disclaimer'),
                    style: const TextStyle(height: 1.45, color: AppColors.muted)),
                const SizedBox(height: 12),
                const RemindersCard(),
                const SizedBox(height: 16),
                if (snap.hasError)
                  Text(s.t('auth_err_generic'), style: const TextStyle(color: AppColors.danger))
                else if (!snap.hasData)
                  const SkeletonList(count: 2)
                else if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(s.t('med_none'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.muted)),
                  )
                else
                  for (final m in list)
                    Container(
                      key: ValueKey(m.id),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 4, 12),
                      decoration: AppTheme.card(radius: 16),
                      child: Row(
                        children: [
                          Expanded(child: MedicineText(medicine: m)),
                          IconButton(
                            tooltip: s.t('edit'),
                            icon: const Icon(Icons.edit_outlined,
                                size: 20, color: AppColors.muted),
                            onPressed: () => _open(m),
                          ),
                          IconButton(
                            tooltip: s.t('delete'),
                            icon: const Icon(Icons.delete_outline,
                                size: 20, color: AppColors.danger),
                            onPressed: () => _delete(m),
                          ),
                        ],
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}
