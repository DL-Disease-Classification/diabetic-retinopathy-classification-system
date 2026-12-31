import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../widgets/common.dart';
import '../widgets/glucose_widgets.dart';
import '../widgets/health_widgets.dart';
import '../widgets/medicine_widgets.dart';
import 'glucose_screen.dart';
import 'questions_screen.dart';

/// "My health" tab: everything the patient writes down themselves. Blood
/// sugar, blood pressure, HbA1c, medicines, and questions for the doctor.
class MyHealthScreen extends StatelessWidget {
  const MyHealthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final uid = AuthService.currentUser?.uid;
    return TabPage(
      title: s.t('health_tab_title'),
      icon: Icons.monitor_heart,
      overlap: true,
      children: [
        if (uid != null) ...[
          GlucoseSummaryCard(
            patientId: uid,
            onOpen: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => GlucoseScreen(patientId: uid))),
            onAdd: () => showAddGlucose(context, uid),
          ),
          const SizedBox(height: 14),
          HealthTiles(patientId: uid),
          const SizedBox(height: 14),
          PatientMedicinesCard(patientId: uid, mine: true),
          const SizedBox(height: 14),
          QuestionsTile(patientId: uid),
        ],
      ],
    );
  }
}
