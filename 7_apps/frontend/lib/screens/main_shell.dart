import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_frame.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'learn_screen.dart';
import 'my_health_screen.dart';
import 'profile_screen.dart';

/// Holds the bottom navigation bar and the 5 main tabs.
/// (Eye scans are done by the doctor, so the patient has no Scan button.)
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  // The open tab lives in AppState (0 home, 1 health, 2 history,
  // 3 learn, 4 profile),
  // so the side menu on wide screens can switch it too.
  final state = AppState.instance;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: state, builder: (context, _) => _build(context));
  }

  Widget _build(BuildContext context) {
    final s = S.of(context);
    final tab = state.patientTab;
    final pages = [
      HomeScreen(onSeeAll: () => state.setPatientTab(2)),
      const MyHealthScreen(),
      const HistoryScreen(),
      const LearnScreen(),
      const ProfileScreen(),
    ];
    // On wide screens the side menu replaces the bottom bar
    final sideNav = FrameInfo.sideNavOf(context);

    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      // Rounded white bar with a soft shadow. The selected tab gets a
      // colored "pill" behind its icon and a bold label.
      bottomNavigationBar: sideNav ? null : Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          boxShadow: [
            BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, -4)),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                final on = states.contains(WidgetState.selected);
                return TextStyle(
                  fontSize: AppText.small,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  color: on ? AppColors.primaryDark : AppColors.muted,
                );
              }),
              iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
                    size: 26,
                    color: states.contains(WidgetState.selected)
                        ? Colors.white
                        : AppColors.muted,
                  )),
            ),
            child: NavigationBar(
              height: 74,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              indicatorColor: AppColors.primary,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              selectedIndex: tab,
              onDestinationSelected: state.setPatientTab,
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home_rounded),
                  label: s.t('nav_home'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.monitor_heart_outlined),
                  selectedIcon: const Icon(Icons.monitor_heart),
                  label: s.t('nav_health'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.visibility_outlined),
                  selectedIcon: const Icon(Icons.visibility_rounded),
                  label: s.t('nav_history'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.menu_book_outlined),
                  selectedIcon: const Icon(Icons.menu_book_rounded),
                  label: s.t('nav_learn'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.person_outline_rounded),
                  selectedIcon: const Icon(Icons.person_rounded),
                  label: s.t('nav_profile'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
