import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../screens/doctor_account_screen.dart';
import '../screens/messages_screen.dart';
import '../screens/profile_screen.dart' show AddDoctorDialog;
import '../services/admin_service.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../theme/app_theme.dart';
import 'account_widgets.dart';
import 'link_requests.dart';

// The side menu and info panel sit outside the page stack (next to it), so
// they open pages and dialogs through the app's navigator key. There is no
// Overlay up here: no tooltips or pop-up menus in these widgets.

NavigatorState? get _nav => AppState.instance.navigatorKey.currentState;
BuildContext? get _navContext => AppState.instance.navigatorKey.currentContext;

/// Back to the first page (the role's home), then [then].
void _goHome([VoidCallback? then]) {
  _nav?.popUntil((r) => r.isFirst);
  then?.call();
}

// ---------------------------------------------------------------------------
// Side menu
// ---------------------------------------------------------------------------

class SideNav extends StatelessWidget {
  final String? role;

  /// Link requests in the menu, for when there's no info panel to hold them.
  final bool showRequests;
  const SideNav({super.key, required this.role, this.showRequests = false});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final state = AppState.instance;

    final items = <Widget>[];
    if (role == 'patient') {
      final tabs = [
        (Icons.home_outlined, Icons.home_rounded, 'nav_home'),
        (Icons.monitor_heart_outlined, Icons.monitor_heart, 'nav_health'),
        (Icons.visibility_outlined, Icons.visibility_rounded, 'nav_history'),
        (Icons.menu_book_outlined, Icons.menu_book_rounded, 'nav_learn'),
      ];
      for (final (i, t) in tabs.indexed) {
        items.add(_NavItem(
          icon: t.$1,
          selectedIcon: t.$2,
          label: s.t(t.$3),
          selected: state.patientTab == i,
          onTap: () => _goHome(() => state.setPatientTab(i)),
        ));
      }
      items.add(_NavItem(
        icon: Icons.mail_outline_rounded,
        selectedIcon: Icons.mail_rounded,
        label: s.t('nav_messages'),
        badge: state.unreadMessages,
        onTap: () {
          final uid = AuthService.currentUser?.uid;
          if (uid == null) return;
          _nav?.push(MaterialPageRoute(builder: (_) => MessagesScreen(patientId: uid)));
        },
      ));
      // Adding a doctor is important, so it has its own place in the menu
      items.add(_NavItem(
        icon: Icons.person_add_alt_1_outlined,
        label: s.t('add_doctor'),
        onTap: () {
          final ctx = _navContext;
          if (ctx != null) showDialog<void>(context: ctx, builder: (_) => const AddDoctorDialog());
        },
      ));
      items.add(_NavItem(
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        label: s.t('nav_profile'),
        selected: state.patientTab == 4,
        onTap: () => _goHome(() => state.setPatientTab(4)),
      ));
    } else if (role == 'doctor') {
      items.add(_NavItem(
        icon: Icons.groups_outlined,
        selectedIcon: Icons.groups_rounded,
        label: s.t('side_patients'),
        selected: true,
        onTap: () => _goHome(),
      ));
      if (showRequests) items.add(const _RequestsNavItem());
      items.add(_NavItem(
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        label: s.t('profile'),
        onTap: () {
          _goHome();
          _nav?.push(MaterialPageRoute(builder: (_) => const DoctorAccountScreen()));
        },
      ));
    } else if (role == 'admin') {
      items.add(_NavItem(
        icon: Icons.verified_user_outlined,
        selectedIcon: Icons.verified_user,
        label: s.t('admin_title'),
        selected: true,
        onTap: () => _goHome(),
      ));
    }

    final isAr = state.locale.languageCode == 'ar';
    return Material(
      color: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Logo
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.remove_red_eye_outlined, color: Colors.white),
                ),
                const SizedBox(width: 10),
                const Text('RetinaCare',
                    style: TextStyle(
                        fontSize: AppText.title, fontWeight: FontWeight.w800, color: AppColors.ink)),
              ],
            ),
            const SizedBox(height: 28),
            ...items,
            const Spacer(),
            // Who is signed in
            _UserCard(role: role),
            const SizedBox(height: 8),
            _NavItem(
              icon: Icons.translate,
              label: isAr ? 'English' : 'العربية',
              dense: true,
              onTap: () => state.setLocale(Locale(isAr ? 'en' : 'ar')),
            ),
            _NavItem(
              icon: Icons.logout,
              label: s.t('logout'),
              dense: true,
              danger: true,
              onTap: () async {
                final ctx = _navContext;
                if (ctx == null) return;
                if (await askSignOut(ctx)) {
                  _goHome();
                  await AuthService.signOut();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// "Link requests" in the doctor's menu, with how many are waiting.
class _RequestsNavItem extends StatefulWidget {
  const _RequestsNavItem();

  @override
  State<_RequestsNavItem> createState() => _RequestsNavItemState();
}

class _RequestsNavItemState extends State<_RequestsNavItem> {
  final stream = LinkService.incomingRequests();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<LinkRequest>>(
      stream: stream,
      builder: (context, snap) => _NavItem(
        icon: Icons.person_add_alt_1_outlined,
        label: S.of(context).t('side_requests'),
        badge: snap.data?.length ?? 0,
        onTap: () {
          final ctx = _navContext;
          if (ctx != null) showLinkRequests(ctx);
        },
      ),
    );
  }
}

/// One menu row. Grows a tinted background on hover, slides its icon a
/// little, and shows a bar on the inner edge when selected.
class _NavItem extends StatefulWidget {
  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final bool selected;
  final bool dense;
  final bool danger;
  final int badge;
  final VoidCallback onTap;
  const _NavItem({
    required this.icon,
    this.selectedIcon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.dense = false,
    this.danger = false,
    this.badge = 0,
  });

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool hover = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 180);
    final sel = widget.selected;
    final color = widget.danger
        ? AppColors.danger
        : sel
            ? AppColors.primaryDark
            : AppColors.ink;
    final bg = sel
        ? AppColors.primarySoft
        : hover
            ? const Color(0xFFC8D8DF)
            : Colors.transparent;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => hover = true),
        onExit: (_) => setState(() => hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: dur,
            curve: Curves.easeOut,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: widget.dense ? 10 : 13),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                // Selected bar on the inner edge
                AnimatedContainer(
                  duration: dur,
                  width: 4,
                  height: sel ? 22 : 0,
                  margin: const EdgeInsetsDirectional.only(end: 10),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                AnimatedSlide(
                  duration: dur,
                  offset: Offset(hover && !sel ? 0.12 : 0, 0),
                  child: Icon(sel ? (widget.selectedIcon ?? widget.icon) : widget.icon,
                      size: widget.dense ? 20 : 24, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(widget.label,
                      style: TextStyle(
                        fontSize: widget.dense ? AppText.body : AppText.bodyLarge,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                        color: color,
                      )),
                ),
                if (widget.badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('${widget.badge}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: AppText.caption,
                            fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  final String? role;
  const _UserCard({required this.role});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final name = AppState.instance.userName;
    final roleKey = switch (role) {
      'doctor' => 'side_role_doctor',
      'admin' => 'side_role_admin',
      _ => 'side_role_patient',
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.primarySoft,
            child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
                Text(s.t(roleKey),
                    style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Info panel (very wide screens only)
// ---------------------------------------------------------------------------

class SidePanel extends StatelessWidget {
  final String? role;
  const SidePanel({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final children = switch (role) {
      'patient' => const [_MyDoctorsPanel(), _MyCodePanel(), _TipPanel()],
      'doctor' => const [_RequestsPanel(), _DoctorCodePanel(), _PatientsCountPanel()],
      'admin' => const [_PendingDoctorsPanel()],
      _ => const <Widget>[],
    };
    return Material(
      color: Colors.transparent,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, c) in children.indexed) ...[
              if (i > 0) const SizedBox(height: 14),
              _FadeIn(delay: i * 90, child: c),
            ],
          ],
        ),
      ),
    );
  }
}

/// White card with a title row, used for every panel block.
class _PanelCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;
  final Color? tint;
  const _PanelCard({required this.icon, required this.title, required this.child, this.tint});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tint ?? Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _MutedText extends StatelessWidget {
  final String text;
  const _MutedText(this.text);

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(fontSize: AppText.small, color: AppColors.muted));
}

// ----- patient -----

class _MyDoctorsPanel extends StatefulWidget {
  const _MyDoctorsPanel();

  @override
  State<_MyDoctorsPanel> createState() => _MyDoctorsPanelState();
}

class _MyDoctorsPanelState extends State<_MyDoctorsPanel> {
  final stream = LinkService.myDoctors();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return _PanelCard(
      icon: Icons.medical_services_outlined,
      title: s.t('my_doctors'),
      child: StreamBuilder<List<DoctorLink>>(
        stream: stream,
        builder: (context, snap) {
          final list = snap.data ?? const <DoctorLink>[];
          if (list.isEmpty) return _MutedText(s.t('no_doctors'));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final d in list)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(d.paused ? Icons.pause_circle_outline : Icons.check_circle_outline,
                          size: 18,
                          color: d.paused ? const Color(0xFF8A5300) : AppColors.success),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          d.doctorName.isEmpty
                              ? s.t('your_doctor')
                              : s.t('by_doctor').replaceAll('{name}', d.doctorName),
                          style: const TextStyle(fontSize: AppText.body),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MyCodePanel extends StatefulWidget {
  const _MyCodePanel();

  @override
  State<_MyCodePanel> createState() => _MyCodePanelState();
}

class _MyCodePanelState extends State<_MyCodePanel> {
  final stream = LinkService.watchMyCode();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return _PanelCard(
      icon: Icons.qr_code_2,
      title: s.t('side_my_code'),
      child: StreamBuilder<String?>(
        stream: stream,
        builder: (context, snap) {
          final code = snap.data;
          if (code == null) return const _MutedText('…');
          return _CopyRow(code: code);
        },
      ),
    );
  }
}

class _TipPanel extends StatelessWidget {
  const _TipPanel();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    // A different tip each day
    final day = DateTime.now().difference(DateTime(2026)).inDays;
    final key = 'side_tip_${day % 5 + 1}';
    return _PanelCard(
      icon: Icons.lightbulb_outline,
      title: s.t('side_tip_title'),
      tint: AppColors.primarySoft,
      child: Text(s.t(key), style: const TextStyle(fontSize: AppText.body, height: 1.5)),
    );
  }
}

// ----- doctor -----

class _RequestsPanel extends StatefulWidget {
  const _RequestsPanel();

  @override
  State<_RequestsPanel> createState() => _RequestsPanelState();
}

class _RequestsPanelState extends State<_RequestsPanel> {
  final stream = LinkService.incomingRequests();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return StreamBuilder<List<LinkRequest>>(
      stream: stream,
      builder: (context, snap) {
        final list = snap.data ?? const <LinkRequest>[];
        return _PanelCard(
          icon: Icons.person_add_alt_1,
          title: s.t('side_requests'),
          tint: list.isEmpty ? null : const Color(0xFFFFF7EA),
          child: list.isEmpty
              ? _MutedText(s.t('side_no_requests'))
              // Accept or reject right here
              : LinkRequestsList(list: list),
        );
      },
    );
  }
}

class _DoctorCodePanel extends StatefulWidget {
  const _DoctorCodePanel();

  @override
  State<_DoctorCodePanel> createState() => _DoctorCodePanelState();
}

class _DoctorCodePanelState extends State<_DoctorCodePanel> {
  final stream = AuthService.userDoc(AuthService.currentUser!.uid)
      .snapshots()
      .map((d) => d.data()?['doctorCode'] as String?);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return _PanelCard(
      icon: Icons.qr_code_2,
      title: s.t('doctor_code_title'),
      child: StreamBuilder<String?>(
        stream: stream,
        builder: (context, snap) {
          final code = snap.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (code == null) const _MutedText('…') else _CopyRow(code: code),
              const SizedBox(height: 6),
              _MutedText(s.t('doctor_code_sub')),
            ],
          );
        },
      ),
    );
  }
}

class _PatientsCountPanel extends StatefulWidget {
  const _PatientsCountPanel();

  @override
  State<_PatientsCountPanel> createState() => _PatientsCountPanelState();
}

class _PatientsCountPanelState extends State<_PatientsCountPanel> {
  final stream = LinkService.myPatients();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return StreamBuilder<List<PatientLink>>(
      stream: stream,
      builder: (context, snap) {
        final list = snap.data ?? const <PatientLink>[];
        final paused = list.where((l) => l.paused).length;
        final noAccount = list.where((l) => !l.hasAccount).length;
        return _PanelCard(
          icon: Icons.groups_outlined,
          title: s.t('side_patients'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CountLine(value: list.length, label: s.t('side_count_patients')),
              _CountLine(value: noAccount, label: s.t('side_count_no_account')),
              _CountLine(value: paused, label: s.t('side_count_paused')),
            ],
          ),
        );
      },
    );
  }
}

// ----- admin -----

class _PendingDoctorsPanel extends StatefulWidget {
  const _PendingDoctorsPanel();

  @override
  State<_PendingDoctorsPanel> createState() => _PendingDoctorsPanelState();
}

class _PendingDoctorsPanelState extends State<_PendingDoctorsPanel> {
  final stream = AdminService.watchDoctors();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return StreamBuilder<List<DoctorAccount>>(
      stream: stream,
      builder: (context, snap) {
        final list = snap.data ?? const <DoctorAccount>[];
        int n(DoctorStatus st) => list.where((d) => d.status == st).length;
        return _PanelCard(
          icon: Icons.verified_user_outlined,
          title: s.t('side_doctors'),
          tint: n(DoctorStatus.pending) > 0 ? const Color(0xFFFFF7EA) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CountLine(value: n(DoctorStatus.pending), label: s.t('admin_pending')),
              _CountLine(value: n(DoctorStatus.verified), label: s.t('admin_verified')),
              _CountLine(value: n(DoctorStatus.rejected), label: s.t('admin_rejected')),
            ],
          ),
        );
      },
    );
  }
}

// ----- small pieces -----

class _CountLine extends StatelessWidget {
  final int value;
  final String label;
  const _CountLine({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          // The number rolls to its new value
          TweenAnimationBuilder<double>(
            tween: Tween(end: value.toDouble()),
            duration: MediaQuery.of(context).disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 500),
            builder: (_, v, __) => SizedBox(
              width: 44,
              child: Text('${v.round()}',
                  style: const TextStyle(
                      fontSize: AppText.title, fontWeight: FontWeight.w800, color: AppColors.primary)),
            ),
          ),
          Expanded(child: Text(label, style: const TextStyle(fontSize: AppText.body))),
        ],
      ),
    );
  }
}

/// A code with a copy button that turns into a check for a moment.
class _CopyRow extends StatefulWidget {
  final String code;
  const _CopyRow({required this.code});

  @override
  State<_CopyRow> createState() => _CopyRowState();
}

class _CopyRowState extends State<_CopyRow> {
  bool copied = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.only(start: 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(widget.code,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                    fontSize: AppText.subtitle, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
          ),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: widget.code));
              setState(() => copied = true);
              _timer?.cancel();
              _timer = Timer(const Duration(seconds: 2), () {
                if (mounted) setState(() => copied = false);
              });
            },
            icon: Icon(copied ? Icons.check : Icons.copy, size: 18),
            label: Text(s.t(copied ? 'copied' : 'copy')),
          ),
        ],
      ),
    );
  }
}

/// Fades and slides a panel card in, one after another.
class _FadeIn extends StatefulWidget {
  final int delay;
  final Widget child;
  const _FadeIn({required this.delay, required this.child});

  @override
  State<_FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<_FadeIn> {
  bool shown = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: 60 + widget.delay), () {
      if (mounted) setState(() => shown = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    return AnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: const Duration(milliseconds: 350),
      child: AnimatedSlide(
        offset: Offset(0, shown ? 0 : 0.08),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
