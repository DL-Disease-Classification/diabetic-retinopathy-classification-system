import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

/// Change password: current one first (Firebase needs it), then the new one twice.
class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final currentCtrl = TextEditingController();
  final newCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  bool saving = false;
  bool show = false;
  String? errorKey;

  @override
  void dispose() {
    for (final c in [currentCtrl, newCtrl, confirmCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final current = currentCtrl.text;
    final next = newCtrl.text;
    String? err;
    if (current.isEmpty || next.isEmpty || confirmCtrl.text.isEmpty) {
      err = 'fill_all';
    } else if (next.length < 6) {
      err = 'auth_err_weak';
    } else if (next != confirmCtrl.text) {
      err = 'pw_err_match';
    } else if (next == current) {
      err = 'pw_err_same';
    }
    if (err != null) {
      setState(() => errorKey = err);
      return;
    }
    setState(() {
      saving = true;
      errorKey = null;
    });
    try {
      await AuthService.changePassword(current, next);
      if (!mounted) return;
      final s = S.of(context);
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(s.t('pw_changed'))));
    } catch (e) {
      if (!mounted) return;
      final wrongCurrent = e is FirebaseAuthException &&
          (e.code == 'invalid-credential' || e.code == 'wrong-password');
      setState(() => errorKey = wrongCurrent ? 'pw_err_current' : AuthService.errorKey(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _field(String label, TextEditingController c, {bool last = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          obscureText: !show,
          textDirection: TextDirection.ltr,
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          onSubmitted: last ? (_) => _save() : null,
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.t('change_password')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(s.t('current_password'), currentCtrl),
            _field(s.t('new_password'), newCtrl),
            _field(s.t('confirm_new_password'), confirmCtrl, last: true),
            CheckboxListTile(
              value: show,
              onChanged: (v) => setState(() => show = v ?? false),
              title: Text(s.t('show_password'),
                  style: const TextStyle(fontSize: AppText.small)),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
            if (errorKey != null)
              Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: saving ? null : () => Navigator.of(context).pop(),
            child: Text(s.t('cancel'))),
        TextButton(
          onPressed: saving ? null : _save,
          child: saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
              : Text(s.t('save')),
        ),
      ],
    );
  }
}

/// Arabic / English switch used on both account pages.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final state = AppState.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.t('language'),
            style: const TextStyle(
                fontSize: AppText.body, fontWeight: FontWeight.w600, color: AppColors.muted)),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'ar', label: Text('العربية')),
            ButtonSegment(value: 'en', label: Text('English')),
          ],
          selected: {state.locale.languageCode},
          showSelectedIcon: false,
          onSelectionChanged: (v) => state.setLocale(Locale(v.first)),
        ),
      ],
    );
  }
}

/// White rounded card holding list tiles (ink effects need the Material).
class TileCard extends StatelessWidget {
  final List<Widget> children;
  const TileCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) items.add(const Divider(height: 1, color: AppColors.border));
      items.add(children[i]);
    }
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Column(children: items),
    );
  }
}

/// Asks before signing out, so the button can't be hit by mistake.
Future<bool> askSignOut(BuildContext context) async {
  final s = S.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(s.t('logout_confirm_title')),
      content: Text(s.t('logout_confirm_body')),
      actions: [
        TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(s.t('cancel'))),
        TextButton(
          onPressed: () => Navigator.of(d).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text(s.t('logout')),
        ),
      ],
    ),
  );
  return ok == true;
}
