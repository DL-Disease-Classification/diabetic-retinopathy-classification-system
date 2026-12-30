import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../theme/app_theme.dart';
import '../widgets/appointment_widgets.dart';
import '../widgets/common.dart';
import '../widgets/medicine_widgets.dart';
import 'messages_screen.dart';
import 'profile_screen.dart' show AddDoctorDialog;
import 'protect_account_screen.dart';
import 'questions_screen.dart';
import 'result_screen.dart';

/// "What do I need today?": appointment, today's medicines, a new message
/// and the latest eye result. Everything else has its own tab.
class HomeScreen extends StatelessWidget {
  final VoidCallback onSeeAll;
  const HomeScreen({super.key, required this.onSeeAll});

  /// How far the first card sits over the header.
  static const double _overlap = 36;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final state = AppState.instance;

    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final latest = state.latest;
        return SafeArea(
          top: false, // the colored header runs under the status bar
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              // One column, so the part over the header can be tapped too
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              HeaderBand(
                overlap: _overlap,
                child: Row(
                  children: [
                    Expanded(child: HeaderGreeting(title: state.userName)),
                    SquareIconButton(
                      icon: Icons.mail_outline_rounded,
                      tooltip: s.t('doctor_messages'),
                      dot: state.unreadMessages > 0,
                      onTap: () => _openMessages(context),
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -_overlap),
                child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
              // Guest account (invite code, no email): warn and suggest finishing it
              if (AuthService.isGuest) ...[
                Material(
                  color: const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const ProtectAccountScreen())),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Color(0xFF8A5300)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.t('protect_title'),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700, color: Color(0xFF8A5300))),
                                const SizedBox(height: 2),
                                Text(s.t('protect_short'),
                                    style: const TextStyle(fontSize: AppText.body, height: 1.4)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Flips by itself in Arabic
                          const Icon(Icons.arrow_forward_ios_rounded,
                              size: 16, color: Color(0xFF8A5300)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // Next appointment, before anything else
              NextAppointmentCard(list: state.appointments),
              // A visit is coming: time to write down what to ask
              if (AuthService.currentUser != null &&
                  state.appointments.any((a) => !a.cancelled)) ...[
                const SizedBox(height: 12),
                QuestionsTile(patientId: AuthService.currentUser!.uid),
              ],
              const SizedBox(height: 20),

              // Only while there's no doctor yet, or a request is waiting
              const _MyDoctorCard(),

              // Today's medicines, to tick off
              if (AuthService.currentUser != null) ...[
                TodayMedicinesCard(patientId: AuthService.currentUser!.uid),
                const SizedBox(height: 20),
              ],

              // Newest unread message from the doctor
              if (state.unreadMessages > 0) ...[
                Text(s.t('new_message'),
                    style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600,
                        color: AppColors.muted)),
                const SizedBox(height: 8),
                Builder(builder: (context) {
                  final m = state.messages.firstWhere((m) => m.unread);
                  // Opens that doctor's conversation directly
                  return MessageCard(
                    message: m,
                    maxLines: 3,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => DoctorThreadScreen(
                          patientId: AuthService.currentUser!.uid,
                          doctorId: m.doctorId,
                          doctorName: m.doctorName),
                    )),
                  );
                }),
                const SizedBox(height: 20),
              ],

              // The eye result, or how to get one
              if (latest != null)
                _LatestCard(scan: latest, onSeeAll: state.scans.length > 1 ? onSeeAll : null)
              else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppTheme.card(),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.visibility_outlined, color: AppColors.primary),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(s.t('scans_by_doctor'),
                            style: const TextStyle(fontSize: AppText.body, height: 1.45)),
                      ),
                    ],
                  ),
                ),
                  ],
                ),
                ),
              ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

void _openMessages(BuildContext context) {
  final uid = AuthService.currentUser?.uid;
  if (uid == null) return;
  Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => MessagesScreen(patientId: uid)));
}

class _LatestCard extends StatelessWidget {
  final ScanResult scan;
  final VoidCallback? onSeeAll; // null = this is the only scan
  const _LatestCard({required this.scan, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final sev = scan.severity;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SectionIcon(Icons.visibility_outlined, SectionStyle.eye),
              const SizedBox(width: 10),
              Expanded(
                child: Text(s.t('latest_result'),
                    style: const TextStyle(
                        fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: sev.soft,
                child: Text('${scan.grade}',
                    style: TextStyle(
                        fontSize: AppText.title, fontWeight: FontWeight.w700, color: sev.ink)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.t(sev.labelKey),
                        style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      '${s.t(scan.eye == Eye.left ? 'left_eye' : 'right_eye')} · '
                      '${formatDate(scan.date, s.isArabic)}',
                      style: const TextStyle(fontSize: AppText.small, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SeverityBar(grade: scan.grade),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => ResultScreen(result: scan))),
            child: Text(s.t('view_report')),
          ),
          if (onSeeAll != null)
            Center(
              child: TextButton(onPressed: onSeeAll, child: Text(s.t('all_scans'))),
            ),
        ],
      ),
    );
  }
}

/// "My doctor" on Home: a big button to add a doctor while there is none, and
/// requests still waiting. Hidden otherwise: the doctors are on the Profile tab.
class _MyDoctorCard extends StatefulWidget {
  const _MyDoctorCard();

  @override
  State<_MyDoctorCard> createState() => _MyDoctorCardState();
}

class _MyDoctorCardState extends State<_MyDoctorCard> {
  final doctors = LinkService.myDoctors();
  final requests = LinkService.myRequests();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return StreamBuilder<List<DoctorLink>>(
      stream: doctors,
      builder: (context, dSnap) => StreamBuilder<List<LinkRequest>>(
        stream: requests,
        builder: (context, rSnap) {
          final list = dSnap.data ?? const <DoctorLink>[];
          final waiting = rSnap.data ?? const <LinkRequest>[];
          if (!dSnap.hasData || (list.isNotEmpty && waiting.isEmpty)) {
            return const SizedBox.shrink();
          }
          final none = list.isEmpty;

          final String line;
          if (list.isNotEmpty) {
            line = s.t('home_doctors_count').replaceAll(
                '{names}',
                list
                    .map((d) => d.doctorName.isEmpty ? s.t('your_doctor') : d.doctorName)
                    .join('، '));
          } else {
            line = s.t('home_no_doctor');
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 20),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: none ? AppColors.primarySoft : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: none ? const Color(0xFFB9DCE6) : AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: none ? Colors.white : AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.medical_services_outlined, color: AppColors.primary),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.t('home_my_doctor'),
                              style: const TextStyle(
                                  fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(line,
                              style: const TextStyle(
                                  fontSize: AppText.body, color: AppColors.muted, height: 1.4)),
                        ],
                      ),
                    ),
                  ],
                ),
                // Requests still waiting for the doctor
                for (final r in waiting) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.hourglass_top, size: 18, color: Color(0xFF8A5300)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.t('home_request_waiting').replaceAll('{name}', r.doctorName),
                          style: const TextStyle(fontSize: AppText.small, color: Color(0xFF8A5300)),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                none
                    ? FilledButton.icon(
                        onPressed: () => showDialog<void>(
                            context: context, builder: (_) => const AddDoctorDialog()),
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            minimumSize: const Size.fromHeight(52)),
                        icon: const Icon(Icons.person_add_alt_1),
                        label: Text(s.t('add_doctor')),
                      )
                    : OutlinedButton.icon(
                        onPressed: () => showDialog<void>(
                            context: context, builder: (_) => const AddDoctorDialog()),
                        icon: const Icon(Icons.person_add_alt_1),
                        label: Text(s.t('add_another_doctor')),
                      ),
              ],
            ),
          );
        },
      ),
    );
  }
}
