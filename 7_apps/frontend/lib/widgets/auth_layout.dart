import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import 'app_frame.dart';
import 'common.dart';

/// Shared look of the pages seen before signing in: welcome, login,
/// create account and invite code.
///
///  - Phone: one column. The welcome page has [AuthHero] on top.
///  - Computer: [AuthBrandPanel] fills one side and stays there while the
///    pages change on the other side (AppFrame puts it there).

/// Teal background behind the drawing.
const _brandGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0B6E8A), Color(0xFF063F50)],
);

/// App icon + name.
class BrandMark extends StatelessWidget {
  final bool onDark;
  const BrandMark({super.key, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: onDark ? Colors.white : AppColors.primary,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(Icons.visibility_outlined,
              color: onDark ? AppColors.primary : Colors.white, size: 20),
        ),
        const SizedBox(width: 10),
        Text(
          S.of(context).t('app_name'),
          style: TextStyle(
            fontSize: AppText.subtitle,
            fontWeight: FontWeight.w700,
            color: onDark ? Colors.white : AppColors.ink,
          ),
        ),
      ],
    );
  }
}

/// Arabic / English switch.
class LanguageButton extends StatelessWidget {
  final bool onDark;
  const LanguageButton({super.key, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final arabic = S.of(context).isArabic;
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: onDark ? Colors.white : AppColors.primary),
      onPressed: () =>
          AppState.instance.setLocale(arabic ? const Locale('en') : const Locale('ar')),
      icon: const Icon(Icons.language, size: 20),
      label: Text(arabic ? 'English' : 'العربية'),
    );
  }
}

/// Page with a top row (back + language) and a form of a comfortable width.
/// On a computer the form sits in the middle of its side.
class AuthPage extends StatelessWidget {
  final bool showBack;
  final List<Widget> children;
  const AuthPage({super.key, this.showBack = true, required this.children});

  @override
  Widget build(BuildContext context) {
    final wide = FrameInfo.brandPanelOf(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Row(
                children: [
                  if (showBack) const BackSquareButton(),
                  const Spacer(),
                  const LanguageButton(),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Align(
                      alignment: wide ? Alignment.center : Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 488),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: children,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Page title + one line under it.
class AuthTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  const AuthTitle({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title,
            style: const TextStyle(
                fontSize: AppText.display, height: 1.25, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(subtitle,
            style: const TextStyle(
                fontSize: AppText.bodyLarge, height: 1.45, color: AppColors.muted)),
        const SizedBox(height: 28),
      ],
    );
  }
}

/// Top of the welcome page on a phone.
class AuthHero extends StatelessWidget {
  const AuthHero({super.key});

  @override
  Widget build(BuildContext context) {
    final height = (MediaQuery.sizeOf(context).height * 0.36).clamp(230.0, 340.0);
    return Container(
      decoration: const BoxDecoration(
        gradient: _brandGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: height,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 12, 16, 0),
                child: Row(
                  children: [BrandMark(onDark: true), Spacer(), LanguageButton(onDark: true)],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                  child: Center(
                    child: LayoutBuilder(
                      builder: (context, box) => FundusIllustration(size: box.biggest.shortestSide),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The side of the window that tells what the app is (computer only).
class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Material(
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: _brandGradient),
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrandMark(onDark: true),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final art = (box.maxHeight * 0.5).clamp(140.0, 380.0);
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 500),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(height: 16),
                                FundusIllustration(size: art < box.maxWidth ? art : box.maxWidth),
                                const SizedBox(height: 32),
                                Text(
                                  s.t('welcome_title'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 32,
                                      height: 1.25,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  s.t('welcome_body'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: AppText.bodyLarge,
                                      height: 1.5,
                                      color: Color(0xFFD5E8EE)),
                                ),
                                const SizedBox(height: 24),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 24,
                                  runSpacing: 12,
                                  children: [
                                    _PanelFeature(Icons.remove_red_eye_outlined, s.t('feat_capture')),
                                    _PanelFeature(Icons.monitor_heart_outlined, s.t('feat_grade')),
                                    _PanelFeature(Icons.medical_services_outlined, s.t('feat_report')),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PanelFeature extends StatelessWidget {
  final IconData icon;
  final String label;
  const _PanelFeature(this.icon, this.label);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: const Color(0xFFF3C9A8)),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(
                fontSize: AppText.body, fontWeight: FontWeight.w600, color: Colors.white)),
      ],
    );
  }
}
