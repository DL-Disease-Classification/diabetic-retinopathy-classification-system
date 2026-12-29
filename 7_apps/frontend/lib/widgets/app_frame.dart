import 'package:flutter/material.dart';

import '../services/app_state.dart';
import 'auth_layout.dart';
import 'side_nav.dart';

/// Lays the app out on wide screens (web on a computer, big tablets).
///
///  - Phones and small tablets: unchanged, full width.
///  - Wider: the app sits in a centered column of a readable width.
///  - Wide and signed in: a side menu next to the column (like Facebook),
///    and on very wide screens a panel with quick info on the other side.
///    In Arabic the menu is on the right, in English on the left.
///  - Wide and signed out: the sign-in pages on one side, the drawing and
///    what the app does on the other.
class AppFrame extends StatelessWidget {
  static const double maxWidth = 760;
  static const double navWidth = 250;
  static const double panelWidth = 300;
  static const double splitWidth = 900;
  final Widget child;
  const AppFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final role = AppState.instance.role;
    final showNav = role != null && w >= maxWidth + navWidth + 40;
    final showPanel = showNav && w >= maxWidth + navWidth + panelWidth + 60;

    if (role == null && w >= splitWidth) {
      final formWidth = (w * 0.45).clamp(440.0, 640.0);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: formWidth,
            child: MediaQuery(
              data: mq.copyWith(size: Size(formWidth, mq.size.height)),
              child: ClipRect(
                  child: FrameInfo(sideNav: false, brandPanel: true, child: child)),
            ),
          ),
          const Expanded(child: AuthBrandPanel()),
        ],
      );
    }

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
      color: const Color(0xFFD9E5EA),
      child: Center(
        child: showNav
            ? Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: navWidth, child: SideNav(
                          key: ValueKey('nav-$role'), role: role, showRequests: !showPanel)),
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
/// [brandPanel] is the same idea for the sign-in pages and the drawing.
class FrameInfo extends InheritedWidget {
  final bool sideNav;
  final bool brandPanel;
  const FrameInfo(
      {super.key, required this.sideNav, this.brandPanel = false, required super.child});

  static bool sideNavOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FrameInfo>()?.sideNav ?? false;

  static bool brandPanelOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FrameInfo>()?.brandPanel ?? false;

  @override
  bool updateShouldNotify(FrameInfo old) =>
      old.sideNav != sideNav || old.brandPanel != brandPanel;
}
