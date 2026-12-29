import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Eye? filter; // null = all

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final state = AppState.instance;

    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final list =
            state.scans.where((x) => filter == null || x.eye == filter).toList();

        // Group by month (list is already newest first)
        final groups = <String, List<ScanResult>>{};
        for (final scan in list) {
          groups.putIfAbsent(monthYear(scan.date, s.isArabic), () => []).add(scan);
        }

        return TabPage(
      title: s.t('scan_history'),
      icon: Icons.visibility_rounded,
      children: [
          Wrap(
                spacing: 8,
                children: [
                  _FilterChip(
                      label: s.t('all'),
                      selected: filter == null,
                      onTap: () => setState(() => filter = null)),
                  _FilterChip(
                      label: s.t('right'),
                      selected: filter == Eye.right,
                      onTap: () => setState(() => filter = Eye.right)),
                  _FilterChip(
                      label: s.t('left'),
                      selected: filter == Eye.left,
                      onTap: () => setState(() => filter = Eye.left)),
                ],
              ),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: Text(s.t('patient_no_scans'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.muted)),
                ),
              for (final entry in groups.entries) ...[
                const SizedBox(height: 20),
                Text(entry.key.toUpperCase(),
                    style: const TextStyle(
                        fontSize: AppText.small,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .6,
                        color: AppColors.muted)),
                const SizedBox(height: 10),
                for (final scan in entry.value)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ScanTile(
                      scan: scan,
                      onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => ResultScreen(result: scan))),
                    ),
                  ),
              ],
              const SizedBox(height: 20),
              const _YearlyReminder(),
      ],
    );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : Colors.white,
      shape: StadiumBorder(
        side: selected ? BorderSide.none : const BorderSide(color: AppColors.inputBorder),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppText.body,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.ink,
            ),
          ),
        ),
      ),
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
