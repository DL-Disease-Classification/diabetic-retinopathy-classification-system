import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return TabPage(
      title: s.t('learn_title'),
      icon: Icons.menu_book_rounded,
      children: [
          _InfoCard(title: s.t('learn_what'), body: s.t('learn_what_body')),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.card(radius: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('learn_grades'),
                    style: const TextStyle(fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                for (final sev in Severity.all)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: sev.soft,
                          child: Text('${sev.grade}',
                              style: TextStyle(
                                  fontSize: AppText.body, fontWeight: FontWeight.w700, color: sev.ink)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(s.t(sev.labelKey))),
                        SizedBox(width: 60, child: SeverityBar(grade: sev.grade)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _InfoCard(title: s.t('learn_prevent'), body: s.t('learn_prevent_body')),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final String body;
  const _InfoCard({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(body,
              style: const TextStyle(fontSize: AppText.body, height: 1.5, color: Color(0xFF3C5361))),
        ],
      ),
    );
  }
}
