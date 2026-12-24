import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../theme/app_theme.dart';
import '../widgets/appointment_widgets.dart';
import '../widgets/common.dart';
import '../widgets/glucose_widgets.dart';
import 'glucose_screen.dart';
import 'messages_screen.dart';
import 'profile_screen.dart' show AddDoctorDialog;
import 'protect_account_screen.dart';
import 'result_screen.dart';

class HomeScreen extends StatelessWidget {
  final VoidCallback onSeeAll;
  const HomeScreen({super.key, required this.onSeeAll});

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
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              HeaderBand(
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
              const SizedBox(height: 20),
              Padding(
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
              const SizedBox(height: 20),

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

              // Blood sugar: latest reading + quick add
              if (AuthService.currentUser != null) ...[
                GlucoseSummaryCard(
                  patientId: AuthService.currentUser!.uid,
                  onOpen: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) =>
                          GlucoseScreen(patientId: AuthService.currentUser!.uid))),
                  onAdd: () => showAddGlucose(context, AuthService.currentUser!.uid),
                ),
                const SizedBox(height: 20),
              ],

              // Who follows my file + a clear way to add a doctor
              const _MyDoctorCard(),
              const SizedBox(height: 20),

              // Scans are done by the doctor
              Container(
                padding: const EdgeInsets.all(16),
                decoration: AppTheme.card(radius: 20),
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
              const SizedBox(height: 20),

              // Latest result
              if (latest != null) ...[
                _LatestCard(scan: latest),
                const SizedBox(height: 20),
              ],

              // Reminder
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.calendar_month_outlined, color: AppColors.primary, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.t('next_checkup'),
                              style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 3),
                          Text(s.t('next_checkup_sub'),
                              style: const TextStyle(fontSize: AppText.body, color: Color(0xFF3C5361))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Recent scans
              Row(
                children: [
                  Expanded(
                    child: Text(s.t('recent_scans'),
                        style: const TextStyle(fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
                  ),
                  TextButton(onPressed: onSeeAll, child: Text(s.t('see_all'))),
                ],
              ),
              const SizedBox(height: 4),
              if (state.scans.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(s.t('no_scans'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.muted)),
                )
              else
                ...state.scans.take(3).map((scan) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ScanTile(
                        scan: scan,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ResultScreen(result: scan))),
                      ),
                    )),
                  ],
                ),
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
  const _LatestCard({required this.scan});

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
              Expanded(
                child: Text(s.t('latest_result'),
                    style: const TextStyle(
                        fontSize: AppText.body, fontWeight: FontWeight.w600, color: AppColors.muted)),
              ),
              Text(formatDate(scan.date, s.isArabic),
                  style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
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
                      '${s.t('confidence')} ${(scan.confidence * 100).round()}%',
                      style: const TextStyle(fontSize: AppText.body, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SeverityBar(grade: scan.grade),
          const SizedBox(height: 6),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => ResultScreen(result: scan))),
            child: Text(s.t('view_report')),
          ),
        ],
      ),
    );
  }
}

/// "My doctor" on Home: who follows the file, requests waiting, and a big
/// button to add a doctor. Stands out while the patient has no doctor yet.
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
          final none = dSnap.hasData && list.isEmpty;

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
