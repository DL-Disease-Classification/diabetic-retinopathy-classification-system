import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../services/scan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/account_widgets.dart';
import '../widgets/app_frame.dart';
import '../widgets/common.dart';
import '../widgets/send_invite.dart';
import 'doctor_account_screen.dart';
import 'patient_detail_screen.dart';

/// Doctor's home: stats, search, and the list of linked patients
/// (each with their latest scan) + "Add patient".
class DoctorHomeScreen extends StatefulWidget {
  const DoctorHomeScreen({super.key});

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  StreamSubscription<List<PatientLink>>? _linksSub;
  final Map<String, StreamSubscription<ScanResult?>> _scanSubs = {};
  /// What each subscription was made for (paused / which scans), so it's
  /// remade when the patient changes their privacy choices.
  final Map<String, String> _subKeys = {};

  List<PatientLink>? links; // null = still loading
  bool failed = false;
  /// Latest scan per patient. Key present + null value = patient has no scans.
  final Map<String, ScanResult?> latest = {};
  String query = '';

  @override
  void initState() {
    super.initState();
    _linksSub = LinkService.myPatients(myName: AppState.instance.userName).listen(
      (list) {
        setState(() => links = list);
        _watchLatestScans(list);
      },
      onError: (_) => setState(() => failed = true),
    );
    // Make sure this doctor has a code patients can send requests with
    LinkService.ensureDoctorCode().catchError((_) => '');
  }

  /// One small live query per patient for their newest scan.
  void _watchLatestScans(List<PatientLink> list) {
    final me = AuthService.currentUser!.uid;
    final byId = {for (final l in list) l.patientId: l};
    for (final id in _scanSubs.keys.toList()) {
      final l = byId[id];
      if (l == null || _subKey(l) != _subKeys[id]) {
        _scanSubs.remove(id)?.cancel();
        _subKeys.remove(id);
        latest.remove(id);
      }
    }
    for (final l in list) {
      final id = l.patientId;
      // Paused by the patient: nothing in the file can be read
      if (l.paused || _scanSubs.containsKey(id)) continue;
      _subKeys[id] = _subKey(l);
      _scanSubs[id] = ScanService.watchLatest(id, onlyBy: l.shareAllScans ? null : me).listen(
        (scan) {
          if (mounted) setState(() => latest[id] = scan);
        },
        onError: (_) {},
      );
    }
  }

  String _subKey(PatientLink l) => '${l.paused}|${l.shareAllScans}';

  @override
  void dispose() {
    _linksSub?.cancel();
    for (final sub in _scanSubs.values) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final all = links ?? [];
    final q = query.trim().toLowerCase();
    final shown = q.isEmpty ? all : all.where((l) => l.name.toLowerCase().contains(q)).toList();

    final needFollowUp = all.where((l) => !l.paused && (latest[l.patientId]?.grade ?? -1) >= 3).length;
    final noScan = all
        .where((l) => !l.paused && latest.containsKey(l.patientId) && latest[l.patientId] == null)
        .length;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          builder: (_) => const AddPatientSheet(),
        ),
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(s.t('add_patient')),
      ),
      body: SafeArea(
        top: false, // the colored header runs under the status bar
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  HeaderBand(
                    overlap: 34,
                    child: Row(
                      children: [
                        Expanded(
                          // Updates right away when the doctor edits their name
                          child: ListenableBuilder(
                            listenable: AppState.instance,
                            builder: (context, _) => HeaderGreeting(
                              title: s
                                  .t('by_doctor')
                                  .replaceAll('{name}', AppState.instance.userName),
                            ),
                          ),
                        ),
                        // On wide screens the side menu has these
                        if (!FrameInfo.sideNavOf(context)) const _DoctorMenu(),
                      ],
                    ),
                  ),
                  // Stat cards sit half over the header
                  Transform.translate(
                    offset: const Offset(0, -34),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          _StatCard(
                            icon: Icons.groups_outlined,
                            value: links == null ? null : all.length,
                            label: s.t('stat_patients'),
                            color: AppColors.primaryDark,
                            bg: AppColors.primarySoft,
                          ),
                          const SizedBox(width: 8),
                          _StatCard(
                            icon: Icons.warning_amber_rounded,
                            value: links == null ? null : needFollowUp,
                            label: s.t('stat_followup'),
                            color: Severity.of(3).ink,
                            bg: Severity.of(3).soft,
                          ),
                          const SizedBox(width: 8),
                          _StatCard(
                            icon: Icons.hourglass_empty_rounded,
                            value: links == null ? null : noScan,
                            label: s.t('stat_no_scan'),
                            color: Severity.of(1).ink,
                            bg: Severity.of(1).soft,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              sliver: SliverList.list(
                children: [
                  // Patients asking to join this doctor's list
                  const _RequestsCard(),
                  Text(s.t('doctor_home_title'),
                      style: const TextStyle(
                          fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),

                  // Search (only useful once there are a few patients)
                  if (all.length > 3) ...[
                    TextField(
                      onChanged: (v) => setState(() => query = v),
                      decoration: InputDecoration(
                        hintText: s.t('search_patients'),
                        prefixIcon: const Icon(Icons.search),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),

            // List / loading / empty
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 96), // room for the button
              sliver: failed
                  ? SliverToBoxAdapter(child: Center(child: Text(s.t('auth_err_generic'))))
                  : links == null
                      ? const SliverToBoxAdapter(child: SkeletonList())
                      : shown.isEmpty
                          ? SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 32),
                                child: Column(
                                  children: [
                                    Icon(all.isEmpty ? Icons.medical_services_outlined : Icons.search_off,
                                        size: 48, color: const Color(0xFF9DBFCB)),
                                    const SizedBox(height: 10),
                                    Text(
                                      s.t(all.isEmpty ? 'no_patients' : 'no_results'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : SliverList.separated(
                              itemCount: shown.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, i) => FadeSlideIn(
                                key: ValueKey(shown[i].patientId),
                                index: i,
                                child: _PatientTile(
                                  link: shown[i],
                                  loaded: latest.containsKey(shown[i].patientId),
                                  lastScan: latest[shown[i].patientId],
                                ),
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small number card at the top (patients / need follow-up / no scan).
class _StatCard extends StatelessWidget {
  final IconData icon;
  final int? value; // null while loading
  final String label;
  final Color color;
  final Color bg;
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white, width: 2), // separates it from the header
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 6),
            // Counts up from 0 when the number arrives or changes
            TweenAnimationBuilder<double>(
              tween: Tween(end: (value ?? 0).toDouble()),
              duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Text(
                value == null ? '–' : '${v.round()}',
                style: TextStyle(
                    fontSize: AppText.headline, fontWeight: FontWeight.w700, color: color),
              ),
            ),
            Text(label,
                maxLines: 2,
                style: TextStyle(fontSize: AppText.caption, color: color)),
          ],
        ),
      ),
    );
  }
}

class _PatientTile extends StatelessWidget {
  final PatientLink link;
  final bool loaded;
  final ScanResult? lastScan;
  const _PatientTile({required this.link, required this.loaded, this.lastScan});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final scan = lastScan;

    // Colored edge = state of the latest scan (grey if none)
    final stripe = (scan == null || link.paused) ? AppColors.inputBorder : scan.severity.bar;
    return Container(
      padding: const EdgeInsetsDirectional.only(start: 5),
      decoration: BoxDecoration(color: stripe, borderRadius: BorderRadius.circular(14)),
      child: Material(
      color: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.horizontal(end: Radius.circular(13)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => PatientDetailScreen(link: link))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              PatientAvatar(patientId: link.patientId, name: link.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(link.name,
                        style: const TextStyle(
                            fontSize: AppText.bodyLarge, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    // Latest scan: colored dot + date + grade
                    if (link.paused)
                      Text(s.t('sharing_paused_short'),
                          style: const TextStyle(fontSize: AppText.small, color: AppColors.muted))
                    else if (!loaded)
                      const SizedBox(height: 18)
                    else if (scan == null)
                      Text(s.t('patient_no_scans'),
                          style: const TextStyle(
                              fontSize: AppText.small, color: AppColors.muted))
                    else
                      Row(
                        children: [
                          CircleAvatar(radius: 5, backgroundColor: scan.severity.bar),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${s.t(scan.severity.shortKey)} · ${formatDate(scan.date, s.isArabic)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: AppText.small, color: scan.severity.ink),
                            ),
                          ),
                        ],
                      ),
                    if (!link.hasAccount) ...[
                      const SizedBox(height: 6),
                      _Badge(text: s.t('no_account_badge')),
                    ],
                  ],
                ),
              ),
              Icon(rtl ? Icons.chevron_left : Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    ));
  }
}

class _Badge extends StatelessWidget {
  final String text;
  const _Badge({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4E5),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text,
            style: const TextStyle(
                fontSize: AppText.caption, fontWeight: FontWeight.w600, color: Color(0xFF8A5300))),
      );
}

/// Bottom sheet with two ways to add a patient.
class AddPatientSheet extends StatefulWidget {
  const AddPatientSheet({super.key});

  @override
  State<AddPatientSheet> createState() => _AddPatientSheetState();
}

class _AddPatientSheetState extends State<AddPatientSheet> {
  bool hasApp = true;
  bool loading = false;
  String? errorKey;
  String? createdInvite; // shown after creating a profile

  final codeCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();

  @override
  void dispose() {
    codeCtrl.dispose();
    nameCtrl.dispose();
    phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = S.of(context);
    final input = hasApp ? codeCtrl.text : nameCtrl.text;
    if (input.trim().isEmpty) {
      setState(() => errorKey = 'required_field');
      return;
    }
    // The patient will type this number to open their file, so it must be right.
    if (!hasApp && !LinkService.isValidPhone(phoneCtrl.text)) {
      setState(() => errorKey = 'phone_invalid');
      return;
    }
    setState(() {
      loading = true;
      errorKey = null;
    });
    try {
      if (hasApp) {
        await LinkService.addByCode(codeCtrl.text, doctorName: AppState.instance.userName);
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(SnackBar(content: Text(s.t('patient_added'))));
      } else {
        final code = await LinkService.createProfile(
          name: nameCtrl.text,
          phone: phoneCtrl.text,
          doctorName: AppState.instance.userName,
        );
        if (mounted) setState(() => createdInvite = code);
      }
    } on LinkException catch (e) {
      if (mounted) setState(() => errorKey = e.key);
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      // keeps the sheet above the keyboard
      padding: EdgeInsets.fromLTRB(
          20, 12, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Text(s.t('add_patient'),
              style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          if (createdInvite != null)
            ..._inviteResult(s)
          else
            ..._form(s),
        ],
      ),
    );
  }

  List<Widget> _form(S s) => [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: Text(s.t('has_app'))),
            ButtonSegment(value: false, label: Text(s.t('no_app'))),
          ],
          selected: {hasApp},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() {
            hasApp = v.first;
            errorKey = null;
          }),
        ),
        const SizedBox(height: 16),
        if (hasApp) ...[
          TextField(
            controller: codeCtrl,
            textCapitalization: TextCapitalization.characters,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: s.t('patient_code'),
              hintText: 'P-XXXXXX',
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 8),
          Text(s.t('patient_code_hint'),
              style: const TextStyle(fontSize: AppText.body, color: AppColors.muted)),
        ] else ...[
          TextField(
            controller: nameCtrl,
            decoration: InputDecoration(labelText: s.t('patient_name')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: phoneCtrl,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
                labelText: s.t('patient_phone'), hintText: '05XXXXXXXX'),
          ),
          const SizedBox(height: 8),
          Text(s.t('no_app_hint'),
              style: const TextStyle(fontSize: AppText.body, color: AppColors.muted)),
        ],
        if (errorKey != null) ...[
          const SizedBox(height: 12),
          Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
        ],
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: loading ? null : _submit,
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(hasApp ? s.t('add') : s.t('create_profile')),
        ),
      ];

  List<Widget> _inviteResult(S s) => [
        InviteCodeCard(
          code: createdInvite!,
          patientName: nameCtrl.text.trim(),
          loadPhone: () async => phoneCtrl.text,
        ),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.t('done')),
        ),
      ];
}

/// Big invite code with a copy button, a send button and an explanation.
class InviteCodeCard extends StatelessWidget {
  final String code;
  final String patientName;
  final Future<String> Function() loadPhone;
  const InviteCodeCard(
      {super.key, required this.code, required this.patientName, required this.loadPhone});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.t('invite_code'),
              style: const TextStyle(
                  fontSize: AppText.body, fontWeight: FontWeight.w600, color: AppColors.muted)),
          const SizedBox(height: 6),
          CopyableCode(code: code),
          const SizedBox(height: 8),
          Text(s.t('invite_hint'),
              style: const TextStyle(fontSize: AppText.body, height: 1.4, color: Color(0xFF3C5361))),
          const SizedBox(height: 14),
          SendInviteButton(code: code, patientName: patientName, loadPhone: loadPhone),
        ],
      ),
    );
  }
}

/// A code in large letters with a copy button. Always left-to-right.
class CopyableCode extends StatelessWidget {
  final String code;
  const CopyableCode({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(code,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                  fontSize: AppText.display,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: AppColors.primary)),
        ),
        IconButton(
          tooltip: s.t('copied'),
          icon: const Icon(Icons.copy_rounded, color: AppColors.primary),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: code));
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(s.t('copied'))));
          },
        ),
      ],
    );
  }
}

/// Account menu in the doctor's header: my account, language, log out.
class _DoctorMenu extends StatelessWidget {
  const _DoctorMenu();

  @override
  Widget build(BuildContext context) {
    // Rebuilds when the name or language changes
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) => _menu(context),
    );
  }

  Widget _menu(BuildContext context) {
    final s = S.of(context);
    final state = AppState.instance;
    final isAr = state.locale.languageCode == 'ar';
    const itemStyle = TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600);

    return MenuAnchor(
      alignmentOffset: const Offset(0, 8),
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(Colors.white),
        shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 6)),
      ),
      menuChildren: [
        // Name at the top, so the doctor sees whose account this is
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Text(state.userName,
              style: const TextStyle(
                  fontSize: AppText.small, color: AppColors.muted, fontWeight: FontWeight.w600)),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.person_outline, color: AppColors.primary),
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const DoctorAccountScreen())),
          child: Text(s.t('profile'), style: itemStyle),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.translate, color: AppColors.primary),
          onPressed: () => state.setLocale(Locale(isAr ? 'en' : 'ar')),
          child: Text(isAr ? 'English' : 'العربية', style: itemStyle),
        ),
        const Divider(height: 1),
        MenuItemButton(
          leadingIcon: const Icon(Icons.logout, color: AppColors.danger),
          onPressed: () async {
            if (await askSignOut(context)) await AuthService.signOut();
          },
          child: Text(s.t('logout'), style: itemStyle.copyWith(color: AppColors.danger)),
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

/// Requests from patients who want to join this doctor's list.
/// Hidden when there are none.
class _RequestsCard extends StatelessWidget {
  const _RequestsCard();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return StreamBuilder<List<LinkRequest>>(
      stream: LinkService.incomingRequests(),
      builder: (context, snap) {
        final list = snap.data ?? const <LinkRequest>[];
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7EA),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFF2D7A6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.person_add_alt_1, color: Color(0xFF8A5300)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.t('requests_title').replaceAll('{n}', '${list.length}'),
                        style: const TextStyle(
                            fontSize: AppText.subtitle, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(s.t('requests_sub'),
                    style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                const SizedBox(height: 6),
                for (final r in list) _RequestTile(request: r),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RequestTile extends StatefulWidget {
  final LinkRequest request;
  const _RequestTile({required this.request});

  @override
  State<_RequestTile> createState() => _RequestTileState();
}

class _RequestTileState extends State<_RequestTile> {
  bool busy = false;

  Future<void> _run(Future<void> Function() action, String doneKey) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => busy = true);
    try {
      await action();
      messenger.showSnackBar(SnackBar(
          content: Text(s.t(doneKey).replaceAll('{name}', widget.request.patientName))));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('auth_err_generic'))));
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _reject() async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(s.t('request_reject_title')),
        content: Text(
            s.t('request_reject_body').replaceAll('{name}', widget.request.patientName)),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(s.t('cancel'))),
          TextButton(
            onPressed: () => Navigator.of(d).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(s.t('reject')),
          ),
        ],
      ),
    );
    if (ok == true) _run(() => LinkService.deleteRequest(widget.request), 'request_rejected');
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final r = widget.request;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          PatientAvatar(patientId: r.patientId, name: r.patientName, hero: false),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.patientName,
                    style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
                Text(formatDate(r.createdAt, s.isArabic),
                    style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
              ],
            ),
          ),
          if (busy)
            const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
          else ...[
            TextButton(
              onPressed: _reject,
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: Text(s.t('reject')),
            ),
            const SizedBox(width: 4),
            FilledButton(
              onPressed: () => _run(
                  () => LinkService.acceptRequest(r, doctorName: AppState.instance.userName),
                  'request_accepted'),
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary, minimumSize: const Size(0, 40)),
              child: Text(s.t('accept')),
            ),
          ],
        ],
      ),
    );
  }
}
