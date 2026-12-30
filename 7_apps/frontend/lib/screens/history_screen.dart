import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/visit_widgets.dart';
import 'result_screen.dart';

/// "My scans" tab: how each eye is now, then the visits.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final state = AppState.instance;

    void open(ScanResult scan) => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ResultScreen(result: scan)));

    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final scans = state.scans;
        return TabPage(
          title: s.t('scan_history'),
          icon: Icons.visibility_rounded,
          overlap: scans.isNotEmpty,
          children: [
            if (scans.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: Text(s.t('patient_no_scans'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted)),
              )
            else ...[
              EyesNowCard(scans: scans, onOpen: open),
              const SizedBox(height: 18),
              Text(s.t('visits_title'),
                  style: const TextStyle(
                      fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              VisitHistory(scans: scans, onOpen: open),
            ],
            const SizedBox(height: 12),
            const _YearlyReminder(),
          ],
        );
      },
    );
  }
}

/// People with diabetes need an eye exam every year.
class _YearlyReminder extends StatelessWidget {
  const _YearlyReminder();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.calendar_month_outlined, color: AppColors.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('next_checkup'),
                    style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(s.t('next_checkup_sub'),
                    style: const TextStyle(fontSize: AppText.body, color: Color(0xFF3C5361))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
