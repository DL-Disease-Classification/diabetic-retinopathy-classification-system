import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/admin_service.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/account_widgets.dart';
import '../widgets/app_frame.dart';
import '../widgets/common.dart';

/// Admin's page: doctors waiting for approval, approved and rejected.
/// Replaces editing `verified` by hand in the Firebase Console.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  DoctorStatus tab = DoctorStatus.pending;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<DoctorAccount>>(
          stream: AdminService.watchDoctors(),
          builder: (context, snap) {
            final all = snap.data ?? const <DoctorAccount>[];
            int count(DoctorStatus st) => all.where((d) => d.status == st).length;
            final shown = all.where((d) => d.status == tab).toList();

            return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                HeaderBand(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.t('admin_title'),
                                style: const TextStyle(
                                    fontSize: AppText.display,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                            const SizedBox(height: 2),
                            Text(s.t('admin_sub'),
                                style: const TextStyle(
                                    fontSize: AppText.body, color: Color(0xCCFFFFFF))),
                          ],
                        ),
                      ),
                      if (!FrameInfo.sideNavOf(context)) const _AdminMenu(),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<DoctorStatus>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                              value: DoctorStatus.pending,
                              label: Text('${s.t('admin_pending')} (${count(DoctorStatus.pending)})')),
                          ButtonSegment(
                              value: DoctorStatus.verified,
                              label: Text('${s.t('admin_verified')} (${count(DoctorStatus.verified)})')),
                          ButtonSegment(
                              value: DoctorStatus.rejected,
                              label: Text('${s.t('admin_rejected')} (${count(DoctorStatus.rejected)})')),
                        ],
                        selected: {tab},
                        onSelectionChanged: (v) => setState(() => tab = v.first),
                      ),
                      const SizedBox(height: 16),
                      if (snap.hasError)
                        Text(s.t('auth_err_generic'),
                            style: const TextStyle(color: AppColors.danger))
                      else if (!snap.hasData)
                        const SkeletonList(count: 3)
                      else if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 40),
                          child: Column(
                            children: [
                              const Icon(Icons.inbox_outlined, size: 48, color: Color(0xFF9DBFCB)),
                              const SizedBox(height: 10),
                              Text(s.t('admin_empty'),
                                  style: const TextStyle(color: AppColors.muted)),
                            ],
                          ),
                        )
                      else
                        for (final (i, d) in shown.indexed)
                          FadeSlideIn(
                            key: ValueKey(d.uid),
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _DoctorCard(doctor: d),
                            ),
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

/// One doctor: their details and the actions for their state.
class _DoctorCard extends StatefulWidget {
  final DoctorAccount doctor;
  const _DoctorCard({required this.doctor});

  @override
  State<_DoctorCard> createState() => _DoctorCardState();
}

class _DoctorCardState extends State<_DoctorCard> {
  bool busy = false;

  Future<void> _run(Future<void> Function() action, String doneKey) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => busy = true);
    try {
      await action();
      messenger.showSnackBar(
          SnackBar(content: Text(s.t(doneKey).replaceAll('{name}', widget.doctor.name))));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('auth_err_generic'))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _approve() async {
    final s = S.of(context);
    final d = widget.doctor;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('admin_approve_title').replaceAll('{name}', d.name)),
        content: Text(s.t('admin_approve_body').replaceAll('{license}', d.licenseNo)),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(s.t('cancel'))),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.success),
            child: Text(s.t('approve')),
          ),
        ],
      ),
    );
    if (ok == true) _run(() => AdminService.approve(d.uid), 'admin_approved');
  }

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(name: widget.doctor.name),
    );
    if (reason != null) _run(() => AdminService.reject(widget.doctor.uid, reason), 'admin_rejected_done');
  }

  Future<void> _revoke() async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('admin_revoke_title').replaceAll('{name}', widget.doctor.name)),
        content: Text(s.t('admin_revoke_body')),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(s.t('cancel'))),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(s.t('admin_revoke')),
          ),
        ],
      ),
    );
    if (ok == true) _run(() => AdminService.revoke(widget.doctor.uid), 'admin_revoked');
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final d = widget.doctor;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(d.name.isEmpty ? '—' : d.name,
              style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
          if (d.email.isNotEmpty)
            Text(d.email,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.start,
                style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          const SizedBox(height: 10),
          _Row(label: s.t('specialty'), value: d.specialty),
          _Row(label: s.t('workplace'), value: d.workplace),
          _Row(label: s.t('license_no'), value: d.licenseNo, copy: true),
          if (d.createdAt.year > 2000)
            _Row(label: s.t('admin_signed_up'), value: formatDate(d.createdAt, s.isArabic)),
          if (d.status == DoctorStatus.rejected && d.rejectReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFDECEC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('${s.t('admin_reason')}: ${d.rejectReason}',
                  style: const TextStyle(fontSize: AppText.small, color: AppColors.danger)),
            ),
          ],
          const SizedBox(height: 12),
          if (busy)
            const Center(
              child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
            )
          else
            Row(
              children: [
                if (d.status != DoctorStatus.verified) ...[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _approve,
                      style: FilledButton.styleFrom(backgroundColor: AppColors.success),
                      icon: const Icon(Icons.check, size: 20),
                      label: Text(s.t('approve')),
                    ),
                  ),
                ],
                if (d.status == DoctorStatus.pending) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _reject,
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                      icon: const Icon(Icons.close, size: 20),
                      label: Text(s.t('reject')),
                    ),
                  ),
                ],
                if (d.status == DoctorStatus.verified)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _revoke,
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                      icon: const Icon(Icons.block, size: 20),
                      label: Text(s.t('admin_revoke')),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final bool copy;
  const _Row({required this.label, required this.value, this.copy = false});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(label,
                style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          ),
          Expanded(
            child: Text(value.isEmpty ? '—' : value,
                style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
          ),
          if (copy && value.isNotEmpty)
            IconButton(
              tooltip: s.t('copy'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy, size: 18, color: AppColors.muted),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(s.t('copied'))));
              },
            ),
        ],
      ),
    );
  }
}

/// Asks for the reason, which the doctor sees on their waiting screen.
class _RejectDialog extends StatefulWidget {
  final String name;
  const _RejectDialog({required this.name});

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final ctrl = TextEditingController();

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final ok = ctrl.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(s.t('admin_reject_title').replaceAll('{name}', widget.name)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.t('admin_reject_body')),
          const SizedBox(height: 10),
          TextField(
            controller: ctrl,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: s.t('admin_reject_hint')),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.t('cancel'))),
        FilledButton(
          onPressed: ok ? () => Navigator.of(context).pop(ctrl.text.trim()) : null,
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          child: Text(s.t('reject')),
        ),
      ],
    );
  }
}

/// Language + log out, same as the doctor's menu.
class _AdminMenu extends StatelessWidget {
  const _AdminMenu();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final state = AppState.instance;
    final isAr = state.locale.languageCode == 'ar';
    return MenuAnchor(
      alignmentOffset: const Offset(0, 8),
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.translate, color: AppColors.primary),
          onPressed: () => state.setLocale(Locale(isAr ? 'en' : 'ar')),
          child: Text(isAr ? 'English' : 'العربية'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.logout, color: AppColors.danger),
          onPressed: () async {
            if (await askSignOut(context)) await AuthService.signOut();
          },
          child: Text(s.t('logout'), style: const TextStyle(color: AppColors.danger)),
        ),
      ],
      builder: (context, controller, _) => SquareIconButton(
        icon: Icons.menu,
        tooltip: s.t('menu'),
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
