import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../widgets/account_widgets.dart';
import '../widgets/common.dart';
import 'doctor_home_screen.dart' show CopyableCode;
import 'protect_account_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Redraws when the name or language changes
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final s = S.of(context);
    final state = AppState.instance;

    return TabPage(
      title: s.t('profile'),
      icon: Icons.person_rounded,
      overlap: true,
      children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.card(),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.primarySoft,
                  child: Icon(Icons.person, color: AppColors.primary, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(state.userName,
                      style: const TextStyle(
                          fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: s.t('edit_name'),
                  icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
                  onPressed: () => showDialog<void>(
                      context: context, builder: (_) => const _RenameDialog()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Code for linking with a doctor
          const _MyCodeCard(),
          const SizedBox(height: 20),

          // The patient's doctors (can remove one)
          const _MyDoctorsCard(),
          const SizedBox(height: 20),

          const LanguageSwitch(),
          const SizedBox(height: 20),

          // Only accounts with an email password can change it
          if (AuthService.hasPassword) ...[
            TileCard(children: [
              ListTile(
                leading: const Icon(Icons.lock_outline, color: AppColors.primary),
                title: Text(s.t('change_password')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showDialog<void>(
                    context: context, builder: (_) => const ChangePasswordDialog()),
              ),
            ]),
            const SizedBox(height: 20),
          ],

          Material(
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            elevation: AppTheme.elevation,
            shadowColor: AppTheme.shadow,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(s.t('about')),
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: s.t('app_name'),
                    applicationVersion: '1.0.0',
                    children: [Text(s.t('disclaimer_long'))],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const Icon(Icons.logout, color: AppColors.danger),
                  title: Text(s.t('logout'),
                      style: const TextStyle(color: AppColors.danger)),
                  // AuthGate notices the sign-out and shows the Welcome screen
                  onTap: () => confirmSignOut(context),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Shows the patient's code (P-XXXXXX) and lets them enter a doctor's invite.
class _MyCodeCard extends StatefulWidget {
  const _MyCodeCard();

  @override
  State<_MyCodeCard> createState() => _MyCodeCardState();
}

class _MyCodeCardState extends State<_MyCodeCard> {
  bool working = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _ensure();
  }

  /// Creates the code the first time (does nothing if it already exists).
  Future<void> _ensure() async {
    setState(() => failed = false);
    try {
      await LinkService.ensurePatientCode(AppState.instance.userName);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _newCode() async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.t('new_code')),
        content: Text(s.t('new_code_body')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.t('cancel'))),
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(s.t('new_code_confirm'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => working = true);
    try {
      await LinkService.newPatientCode(AppState.instance.userName);
      // No need to update the screen: it listens to the code in Firestore.
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(s.t('new_code_err')),
        ));
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> _enterInvite() async {
    final s = S.of(context);
    final linked = await showDialog<bool>(
      context: context,
      builder: (_) => const _InviteDialog(),
    );
    if (linked == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('link_done'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.t('my_code'),
              style: const TextStyle(
                  fontSize: AppText.body, fontWeight: FontWeight.w600, color: AppColors.muted)),
          const SizedBox(height: 6),
          StreamBuilder<String?>(
            stream: LinkService.watchMyCode(),
            builder: (context, snap) {
              final code = snap.data;
              if (code != null && !working) return CopyableCode(code: code);
              if (failed && code == null) {
                return Row(
                  children: [
                    Expanded(
                      child: Text(s.t('auth_err_generic'),
                          style: const TextStyle(color: AppColors.danger)),
                    ),
                    IconButton(icon: const Icon(Icons.refresh), onPressed: _ensure),
                  ],
                );
              }
              return const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
              );
            },
          ),
          const SizedBox(height: 4),
          Text(s.t('my_code_sub'),
              style: const TextStyle(fontSize: AppText.body, color: AppColors.muted)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: working ? null : _newCode,
              child: Text(s.t('new_code')),
            ),
          ),
          const Divider(height: 24, color: AppColors.border),
          TextButton.icon(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: _enterInvite,
            icon: const Icon(Icons.vpn_key_outlined, size: 20),
            label: Text(s.t('have_invite')),
          ),
        ],
      ),
    );
  }
}

/// Dialog where the patient types the doctor's invite code.
/// It owns its TextEditingController and disposes it only after the
/// closing animation finishes (disposing it earlier crashes the app).
class _InviteDialog extends StatefulWidget {
  const _InviteDialog();

  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  final ctrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  String? errorKey;
  bool loading = false;

  @override
  void dispose() {
    ctrl.dispose();
    phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ctrl.text.trim().isEmpty) return;
    if (!LinkService.isValidPhone(phoneCtrl.text)) {
      setState(() => errorKey = 'phone_invalid');
      return;
    }
    setState(() {
      loading = true;
      errorKey = null;
    });
    try {
      await LinkService.claimInvite(ctrl.text, phoneCtrl.text,
          myName: AppState.instance.userName);
      if (mounted) Navigator.of(context).pop(true);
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
    return AlertDialog(
      title: Text(s.t('have_invite')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: s.t('enter_invite'), hintText: 'I-XXXXXX'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: phoneCtrl,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: s.t('your_phone'), hintText: '05XXXXXXXX'),
            onSubmitted: (_) => _submit(),
          ),
          if (errorKey != null) ...[
            const SizedBox(height: 8),
            Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: loading ? null : () => Navigator.of(context).pop(false),
          child: Text(s.t('cancel')),
        ),
        TextButton(
          onPressed: loading ? null : _submit,
          child: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
              : Text(s.t('add')),
        ),
      ],
    );
  }
}

/// Guests (invite code, no email) lose their account if they sign out,
/// so warn them first and offer to protect the account right there.
Future<void> confirmSignOut(BuildContext context) async {
  if (!AuthService.isGuest) {
    if (await askSignOut(context)) await AuthService.signOut();
    return;
  }
  final s = S.of(context);
  final choice = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFF8A5300), size: 32),
      title: Text(s.t('guest_logout_title')),
      content: Text(s.t('guest_logout_body')),
      actionsAlignment: MainAxisAlignment.center,
      actionsOverflowDirection: VerticalDirection.down,
      actions: [
        // Main choice: finish creating the account
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop('protect'),
            icon: const Icon(Icons.how_to_reg_outlined, size: 18),
            label: Text(s.t('protect_title')),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('logout'),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(s.t('guest_logout_anyway')),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.t('cancel')),
          ),
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  if (choice == 'protect') {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ProtectAccountScreen()));
  } else if (choice == 'logout') {
    await AuthService.signOut();
  }
}

/// Change the patient's name (updates every doctor's list too).
class _RenameDialog extends StatefulWidget {
  const _RenameDialog();

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final ctrl = TextEditingController(text: AppState.instance.userName);
  bool saving = false;
  String? errorKey;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = ctrl.text.trim();
    if (name.isEmpty) {
      setState(() => errorKey = 'required_field');
      return;
    }
    setState(() {
      saving = true;
      errorKey = null;
    });
    try {
      await LinkService.renamePatient(name);
      AppState.instance.userName = name;
      AppState.instance.refresh();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => errorKey = AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.t('edit_name')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(controller: ctrl, autofocus: true, onSubmitted: (_) => _save()),
          if (errorKey != null) ...[
            const SizedBox(height: 8),
            Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
          ],
        ],
      ),
      actions: [
        TextButton(
            onPressed: saving ? null : () => Navigator.of(context).pop(),
            child: Text(s.t('cancel'))),
        TextButton(onPressed: saving ? null : _save, child: Text(s.t('save'))),
      ],
    );
  }
}

/// "My doctors": who can see my file, what each one can see, and requests
/// the patient has sent. The patient controls sharing instead of removing doctors.
class _MyDoctorsCard extends StatelessWidget {
  const _MyDoctorsCard();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    // Material (not a plain decorated box) so the list rows' tap ripple shows
    return Material(
      color: Colors.white,
      elevation: AppTheme.elevation,
      shadowColor: AppTheme.shadow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.t('my_doctors'),
                style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(s.t('my_doctors_sub_privacy'),
                style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
            const SizedBox(height: 6),
            StreamBuilder<List<DoctorLink>>(
              stream: LinkService.myDoctors(),
              builder: (context, snap) {
                if (!snap.hasData) return const SkeletonList(count: 1);
                final list = snap.data!;
                if (list.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(s.t('no_doctors'), style: const TextStyle(color: AppColors.muted)),
                  );
                }
                return Column(
                  children: [
                    for (final (i, d) in list.indexed)
                      FadeSlideIn(
                        key: ValueKey(d.doctorId),
                        index: i,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.primarySoft,
                            child: Icon(Icons.medical_services_outlined,
                                color: AppColors.primary, size: 20),
                          ),
                          title: Text(d.doctorName.isEmpty
                              ? s.t('your_doctor')
                              : s.t('by_doctor').replaceAll('{name}', d.doctorName)),
                          subtitle: Text(_summary(s, d),
                              style: TextStyle(
                                  fontSize: AppText.small,
                                  color: d.paused ? const Color(0xFF8A5300) : AppColors.muted)),
                          trailing: const Icon(Icons.tune, color: AppColors.primary),
                          onTap: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.white,
                            shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                            builder: (_) => _PrivacySheet(doctorId: d.doctorId),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const _MyRequests(),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: OutlinedButton.icon(
                onPressed: () => showDialog<void>(
                    context: context, builder: (_) => const AddDoctorDialog()),
                icon: const Icon(Icons.person_add_alt_1),
                label: Text(s.t('add_doctor')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One line under the doctor's name: what this doctor can see.
  static String _summary(S s, DoctorLink d) {
    if (d.paused) return s.t('sharing_paused_short_patient');
    if (d.shareGlucose && d.shareAllScans) return s.t('sharing_full');
    return s.t('sharing_limited');
  }
}

/// The patient's privacy choices for one doctor (live, saved on each switch).
class _PrivacySheet extends StatelessWidget {
  final String doctorId;
  const _PrivacySheet({required this.doctorId});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: StreamBuilder<List<DoctorLink>>(
          stream: LinkService.myDoctors(),
          builder: (context, snap) {
            final d = snap.data?.where((x) => x.doctorId == doctorId).firstOrNull;
            if (d == null) return const SizedBox(height: 120);
            final name = d.doctorName.isEmpty
                ? s.t('your_doctor')
                : s.t('by_doctor').replaceAll('{name}', d.doctorName);

            Future<void> save({bool? paused, bool? glucose, bool? allScans}) async {
              try {
                await LinkService.setSharing(doctorId,
                    paused: paused, shareGlucose: glucose, shareAllScans: allScans);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(s.t('auth_err_generic'))));
                }
              }
            }

            /// Hiding something can affect the treatment, so ask first.
            Future<bool> sureToHide() async =>
                await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: Text(s.t('privacy_hide_title').replaceAll('{name}', name)),
                    content: Text(s.t('privacy_hide_body')),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(false),
                          child: Text(s.t('privacy_keep'))),
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                        child: Text(s.t('privacy_hide')),
                      ),
                    ],
                  ),
                ) ??
                false;

            return Column(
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
                Text(s.t('privacy_title'),
                    style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(name, style: const TextStyle(fontSize: AppText.body, color: AppColors.muted)),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: !d.paused,
                  onChanged: (v) async {
                    if (v || await sureToHide()) await save(paused: !v);
                  },
                  title: Text(s.t('privacy_share_file'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(s.t(d.paused ? 'privacy_share_file_off' : 'privacy_share_file_on')),
                ),
                const Divider(color: AppColors.border),
                // Finer choices only matter while sharing is on
                Opacity(
                  opacity: d.paused ? 0.45 : 1,
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: d.shareGlucose,
                        onChanged: d.paused
                            ? null
                            : (v) async {
                                if (v || await sureToHide()) await save(glucose: v);
                              },
                        title: Text(s.t('privacy_glucose')),
                        subtitle: Text(s.t('privacy_glucose_sub')),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: d.shareAllScans,
                        onChanged: d.paused
                            ? null
                            : (v) async {
                                if (v || await sureToHide()) await save(allScans: v);
                              },
                        title: Text(s.t('privacy_all_scans')),
                        subtitle: Text(s.t('privacy_all_scans_sub')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(s.t('privacy_note'),
                    style: const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                  child: Text(s.t('done')),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The patient's requests still waiting for a doctor to accept.
class _MyRequests extends StatelessWidget {
  const _MyRequests();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return StreamBuilder<List<LinkRequest>>(
      stream: LinkService.myRequests(),
      builder: (context, snap) {
        final list = snap.data ?? const <LinkRequest>[];
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(
          children: [
            for (final r in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFFF1DC),
                  child: Icon(Icons.hourglass_top, color: Color(0xFF8A5300), size: 20),
                ),
                title: Text(s.t('by_doctor').replaceAll('{name}', r.doctorName)),
                subtitle: Text(s.t('request_waiting'),
                    style: const TextStyle(fontSize: AppText.small, color: Color(0xFF8A5300))),
                trailing: TextButton(
                  onPressed: () => LinkService.deleteRequest(r),
                  child: Text(s.t('cancel_request')),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Patient types a doctor's code, sees who it is, and sends a request.
/// Opened from Home, the side menu and «My doctors».
class AddDoctorDialog extends StatefulWidget {
  const AddDoctorDialog({super.key});

  @override
  State<AddDoctorDialog> createState() => AddDoctorDialogState();
}

class AddDoctorDialogState extends State<AddDoctorDialog> {
  final ctrl = TextEditingController();
  DoctorInfo? found;
  bool busy = false;
  String? errorKey;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    if (ctrl.text.trim().isEmpty) {
      setState(() => errorKey = 'fill_all');
      return;
    }
    setState(() {
      busy = true;
      errorKey = null;
    });
    try {
      final d = await LinkService.lookupDoctor(ctrl.text);
      if (mounted) setState(() => found = d);
    } on LinkException catch (e) {
      if (mounted) setState(() => errorKey = e.key);
    } catch (_) {
      if (mounted) setState(() => errorKey = 'auth_err_generic');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _send() async {
    final s = S.of(context);
    setState(() {
      busy = true;
      errorKey = null;
    });
    try {
      await LinkService.requestDoctor(found!, myName: AppState.instance.userName);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(s.t('request_sent'))));
    } on LinkException catch (e) {
      if (mounted) setState(() => errorKey = e.key);
    } catch (_) {
      if (mounted) setState(() => errorKey = 'auth_err_generic');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final d = found;
    return AlertDialog(
      title: Text(s.t('add_doctor')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (d == null) ...[
              Text(s.t('add_doctor_body'), style: const TextStyle(height: 1.4)),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                textDirection: TextDirection.ltr,
                textCapitalization: TextCapitalization.characters,
                onSubmitted: (_) => _find(),
                decoration: const InputDecoration(hintText: 'D-XXXXXX'),
              ),
            ] else ...[
              // Who the code belongs to, so the patient can check before sending
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.t('by_doctor').replaceAll('{name}', d.name),
                        style: const TextStyle(
                            fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                    if (d.specialty.isNotEmpty) Text(d.specialty),
                    if (d.workplace.isNotEmpty)
                      Text(d.workplace, style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(s.t('request_explain'), style: const TextStyle(height: 1.4)),
            ],
            if (errorKey != null) ...[
              const SizedBox(height: 10),
              Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy
              ? null
              : () => d == null
                  ? Navigator.of(context).pop()
                  : setState(() {
                      found = null;
                      errorKey = null;
                    }),
          child: Text(s.t(d == null ? 'cancel' : 'back')),
        ),
        FilledButton(
          onPressed: busy ? null : (d == null ? _find : _send),
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(s.t(d == null ? 'find_doctor' : 'send_request')),
        ),
      ],
    );
  }
}
