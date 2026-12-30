import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/reminders.dart';
import '../theme/app_theme.dart';

/// On the medicines page: whether the phone rings at dose times, with a
/// button to allow it or to try it.
class RemindersCard extends StatefulWidget {
  const RemindersCard({super.key});

  @override
  State<RemindersCard> createState() => _RemindersCardState();
}

class _RemindersCardState extends State<RemindersCard> {
  bool? on; // null = not known yet
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // Coming back from the phone's settings
    _life = AppLifecycleListener(onResume: _check);
    _check();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (!Reminders.supported) return;
    final v = await Reminders.allowed();
    if (mounted) setState(() => on = v);
  }

  Future<void> _allow() async {
    final v = await Reminders.allow();
    if (mounted) setState(() => on = v);
  }

  Future<void> _test() async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Reminders.test();
      messenger.showSnackBar(SnackBar(content: Text(s.t('rem_test_sent'))));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('rem_failed'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    if (!Reminders.supported) {
      return Text(s.t('rem_web'),
          style: const TextStyle(fontSize: AppText.small, color: AppColors.muted));
    }
    final off = on == false;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: off ? const Color(0xFFFFF4E5) : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(off ? Icons.notifications_off_outlined : Icons.notifications_active_outlined,
              color: off ? const Color(0xFF8A5300) : AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(s.t(off ? 'rem_off' : 'rem_on'),
                style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: on == null ? null : (off ? _allow : _test),
            child: Text(s.t(off ? 'rem_allow' : 'rem_test')),
          ),
        ],
      ),
    );
  }
}
