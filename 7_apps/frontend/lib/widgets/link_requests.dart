import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/link_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Requests from patients who want to join this doctor's list. They stay out
/// of the middle of the page:
///  - very wide screens: in the side panel, answered right there
///  - other wide screens: a row with a number in the side menu
///  - phones: a button with a number in the header
/// The last two open [showLinkRequests].

/// All waiting requests in a dialog.
void showLinkRequests(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _RequestsDialog());

class _RequestsDialog extends StatefulWidget {
  const _RequestsDialog();

  @override
  State<_RequestsDialog> createState() => _RequestsDialogState();
}

class _RequestsDialogState extends State<_RequestsDialog> {
  final stream = LinkService.incomingRequests();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.t('side_requests')),
      content: SizedBox(
        width: 380,
        child: StreamBuilder<List<LinkRequest>>(
          stream: stream,
          builder: (context, snap) {
            if (snap.hasError) return Text(s.t('auth_err_generic'));
            if (!snap.hasData) return const SkeletonList(count: 1);
            final list = snap.data!;
            if (list.isEmpty) {
              return Text(s.t('side_no_requests'),
                  style: const TextStyle(color: AppColors.muted));
            }
            return SingleChildScrollView(child: LinkRequestsList(list: list));
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.t('done'))),
      ],
    );
  }
}

/// A short reminder, then every request with accept / reject.
class LinkRequestsList extends StatelessWidget {
  final List<LinkRequest> list;
  const LinkRequestsList({super.key, required this.list});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(S.of(context).t('requests_sub'),
            style: const TextStyle(fontSize: AppText.small, height: 1.4, color: AppColors.muted)),
        for (final r in list) _RequestTile(key: ValueKey(r.patientId), request: r),
      ],
    );
  }
}

/// Phone header: opens the requests, with their number on it.
/// Hidden when there are none.
class RequestsButton extends StatefulWidget {
  const RequestsButton({super.key});

  @override
  State<RequestsButton> createState() => _RequestsButtonState();
}

class _RequestsButtonState extends State<RequestsButton> {
  final stream = LinkService.incomingRequests();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<LinkRequest>>(
      stream: stream,
      builder: (context, snap) {
        final n = snap.data?.length ?? 0;
        if (n == 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsetsDirectional.only(end: 10),
          child: Badge(
            label: Text('$n'),
            backgroundColor: AppColors.danger,
            child: SquareIconButton(
              icon: Icons.person_add_alt_1,
              tooltip: S.of(context).t('side_requests'),
              onTap: () => showLinkRequests(context),
            ),
          ),
        );
      },
    );
  }
}

class _RequestTile extends StatefulWidget {
  final LinkRequest request;
  const _RequestTile({super.key, required this.request});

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
      // The side panel is outside the page stack, so it needs the app's own
      context: AppState.instance.navigatorKey.currentContext ?? context,
      builder: (d) => AlertDialog(
        title: Text(s.t('request_reject_title')),
        content:
            Text(s.t('request_reject_body').replaceAll('{name}', widget.request.patientName)),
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
    if (ok == true && mounted) {
      _run(() => LinkService.deleteRequest(widget.request), 'request_rejected');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final r = widget.request;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PatientAvatar(patientId: r.patientId, name: r.patientName, hero: false),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.patientName,
                        style: const TextStyle(
                            fontSize: AppText.body, fontWeight: FontWeight.w600)),
                    Text(formatDate(r.createdAt, s.isArabic),
                        style:
                            const TextStyle(fontSize: AppText.caption, color: AppColors.muted)),
                  ],
                ),
              ),
              if (busy)
                const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: busy
                      ? null
                      : () => _run(
                          () => LinkService.acceptRequest(r,
                              doctorName: AppState.instance.userName),
                          'request_accepted'),
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary, minimumSize: const Size(0, 40)),
                  child: Text(s.t('accept')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  onPressed: busy ? null : _reject,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger, minimumSize: const Size(0, 40)),
                  child: Text(s.t('reject')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
