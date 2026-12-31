import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/reminders.dart';
import '../theme/app_theme.dart';
import 'admin_home_screen.dart';
import 'doctor_home_screen.dart';
import 'main_shell.dart';
import 'pending_screen.dart';
import 'role_select_screen.dart';
import 'welcome_screen.dart';

/// The app's root. Listens to login state and the user's Firestore profile:
///
///   not signed in            → WelcomeScreen
///   signed in, no role yet   → RoleSelectScreen
///   patient                  → MainShell (patient app)
///   doctor, verified         → DoctorHomeScreen
///   doctor, not verified     → PendingScreen (or the reason, if rejected)
///   admin                    → AdminHomeScreen (role set in the Console)
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.authChanges(),
      builder: (context, authSnap) {
        if (authSnap.connectionState == ConnectionState.waiting) {
          return const _Loading();
        }
        final user = authSnap.data;
        if (user == null) return const WelcomeScreen();

        return StreamBuilder(
          stream: AuthService.userDoc(user.uid).snapshots(),
          builder: (context, docSnap) {
            if (!docSnap.hasData) return const _Loading();
            final data = docSnap.data!.data();
            final role = data?['role'] as String?;
            final verified = data?['verified'] == true;

            final name = (data?['name'] as String?) ?? user.displayName ?? '';
            if (name.isNotEmpty) AppState.instance.userName = name;

            AppState.instance.setRole(role); // side menu on wide screens
            if (role == null) return const RoleSelectScreen();
            if (role == 'admin') return const AdminHomeScreen();
            if (role == 'doctor') {
              if (verified) return const DoctorHomeScreen();
              return PendingScreen(
                rejected: data?['rejected'] == true,
                reason: (data?['rejectReason'] as String?) ?? '',
                licenseNo: (data?['licenseNo'] as String?) ?? '',
                specialty: (data?['specialty'] as String?) ?? '',
                workplace: (data?['workplace'] as String?) ?? '',
              );
            }
            Reminders.start(user.uid);
            return const MainShell();
          },
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
}
