import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/link_service.dart';
import '../theme/app_theme.dart';

/// Sends a patient's invite code to their phone. It opens WhatsApp or the
/// SMS app with the message ready, and the doctor presses send there: the
/// app itself sends nothing, so it needs no paid SMS service.
class SendInviteButton extends StatefulWidget {
  final String code;
  final String patientName;

  /// The number the doctor typed when making the file.
  final Future<String> Function() loadPhone;
  const SendInviteButton(
      {super.key, required this.code, required this.patientName, required this.loadPhone});

  @override
  State<SendInviteButton> createState() => _SendInviteButtonState();
}

class _SendInviteButtonState extends State<SendInviteButton> {
  bool loading = false;
  String? errorKey;

  Future<void> _open() async {
    setState(() {
      loading = true;
      errorKey = null;
    });
    String phone = '';
    String? error;
    try {
      phone = await widget.loadPhone();
      if (!LinkService.isValidPhone(phone)) error = 'send_no_phone';
    } catch (_) {
      error = 'auth_err_generic';
    }
    if (!mounted) return;
    setState(() {
      loading = false;
      errorKey = error;
    });
    if (error != null) return;
    showDialog<void>(
      context: context,
      builder: (_) =>
          _SendInviteDialog(code: widget.code, patientName: widget.patientName, phone: phone),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: loading ? null : _open,
          icon: const Icon(Icons.send_outlined, size: 18),
          label: Text(s.t('send_invite')),
        ),
        if (errorKey != null) ...[
          const SizedBox(height: 8),
          Text(s.t(errorKey!), style: const TextStyle(color: AppColors.danger)),
        ],
      ],
    );
  }
}

class _SendInviteDialog extends StatefulWidget {
  final String code;
  final String patientName;
  final String phone;
  const _SendInviteDialog({required this.code, required this.patientName, required this.phone});

  @override
  State<_SendInviteDialog> createState() => _SendInviteDialogState();
}

class _SendInviteDialogState extends State<_SendInviteDialog> {
  // Palestinian numbers are on WhatsApp with either of these
  static const countries = ['970', '972'];

  late final String? typedCountry = LinkService.countryCode(widget.phone);
  late String country = typedCountry ?? countries.first;
  String? noteKey; // copied, or couldn't open the app
  bool failed = false;

  String get number => '$country${LinkService.phoneKey(widget.phone)}';

  String _message(S s) => s
      .t('invite_message')
      .replaceAll('{name}', widget.patientName)
      .replaceAll('{doctor}', AppState.instance.userName)
      .replaceAll('{code}', widget.code);

  Future<void> _launch(String url) async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      // no app on this device can open it
    }
    if (!mounted) return;
    setState(() {
      failed = !ok;
      noteKey = ok ? null : 'send_failed';
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Uri.encodeComponent(_message(s));
    // Computers have no SMS app (on the web this is the browser's device)
    final hasSms = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;

    return AlertDialog(
      title: Text(s.t('send_invite')),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.patientName, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('+$country ${LinkService.phoneKey(widget.phone)}',
                  textDirection: TextDirection.ltr,
                  textAlign: s.isArabic ? TextAlign.right : TextAlign.left,
                  style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              // Whoever gets the code on this number can open the file
              Text(s.t('send_check'),
                  style: const TextStyle(height: 1.4, color: Color(0xFF8A5300))),
              if (typedCountry == null) ...[
                const SizedBox(height: 16),
                SegmentedButton<String>(
                  segments: [
                    for (final c in countries)
                      ButtonSegment(
                          value: c, label: Text('+$c', textDirection: TextDirection.ltr)),
                  ],
                  selected: {country},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setState(() => country = v.first),
                ),
                const SizedBox(height: 6),
                Text(s.t('send_country_hint'),
                    style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
              ],
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => _launch('https://wa.me/$number?text=$text'),
                icon: const Icon(Icons.chat_outlined, size: 20),
                label: Text(s.t('send_whatsapp')),
              ),
              if (hasSms) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _launch('sms:+$number?body=$text'),
                  icon: const Icon(Icons.sms_outlined, size: 20),
                  label: Text(s.t('send_sms')),
                ),
              ],
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _message(s)));
                  setState(() {
                    failed = false;
                    noteKey = 'copied';
                  });
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(s.t('send_copy')),
              ),
              if (noteKey != null)
                Text(s.t(noteKey!),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: failed ? AppColors.danger : AppColors.success)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.t('done'))),
      ],
    );
  }
}
