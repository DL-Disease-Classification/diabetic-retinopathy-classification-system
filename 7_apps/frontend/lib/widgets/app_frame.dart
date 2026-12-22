import 'package:flutter/material.dart';

import '../services/app_state.dart';
import 'side_nav.dart';

/// Lays the app out on wide screens (web on a computer, big tablets).
///
///  - Phones and small tablets: unchanged, full width.
///  - Wider: the app sits in a centered column of a readable width.
///  - Wide and signed in: a side menu next to the column (like Facebook),
///    and on very wide screens a panel with quick info on the other side.
///    In Arabic the menu is on the right, in English on the left.
class AppFrame extends StatelessWidget {
  static const double maxWidth = 760;
  static const double navWidth = 250;
  static const double panelWidth = 300;
  final Widget child;
  const AppFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final role = AppState.instance.role;
    final showNav = role != null && w >= maxWidth + navWidth + 40;
    final showPanel = showNav && w >= maxWidth + navWidth + panelWidth + 60;

    if (!showNav && w <= maxWidth + 40) return FrameInfo(sideNav: false, child: child);

    final column = Container(
      width: maxWidth,
      decoration: const BoxDecoration(
        boxShadow: [BoxShadow(color: Color(0x1A0B2A3A), blurRadius: 24)],
      ),
      // Screens inside think the window is this wide, so dialogs,
      // sheets and menus line up with the column.
      child: MediaQuery(
        data: mq.copyWith(size: Size(maxWidth, mq.size.height)),
        child: ClipRect(child: FrameInfo(sideNav: showNav, child: child)),
      ),
    );

    return ColoredBox(
      color: const Color(0xFFE3EAEF),
      child: Center(
        child: showNav
            ? Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: navWidth, child: SideNav(key: ValueKey('nav-$role'), role: role)),
                  column,
                  if (showPanel)
                    SizedBox(
                        width: panelWidth,
                        child: SidePanel(key: ValueKey('panel-$role'), role: role)),
                ],
              )
            : column,
      ),
    );
  }
}

/// Tells screens whether the side menu is showing, so they can hide their
/// own bottom bar or menu button instead of showing the same thing twice.
class FrameInfo extends InheritedWidget {
  final bool sideNav;
  const FrameInfo({super.key, required this.sideNav, required super.child});

  static bool sideNavOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FrameInfo>()?.sideNav ?? false;

  @override
  bool updateShouldNotify(FrameInfo old) => old.sideNav != sideNav;
}
