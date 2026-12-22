import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../theme/app_theme.dart';
import 'local_image.dart';

/// Square back button (auto-mirrors in Arabic).
class BackSquareButton extends StatelessWidget {
  final VoidCallback? onTap;
  const BackSquareButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return SquareIconButton(
      icon: Icons.arrow_back_ios_new_rounded,
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onTap: onTap ?? () => Navigator.of(context).maybePop(),
      mirror: true,
    );
  }
}

class SquareIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool mirror;
  final bool dot;
  const SquareIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.mirror = false,
    this.dot = false,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget i = Icon(icon, size: 20, color: AppColors.ink);
    // arrow_back_ios_new points left; flip it in Arabic
    if (mirror && rtl) {
      i = Transform.flip(flipX: true, child: i);
    }
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                i,
                if (dot)
                  const PositionedDirectional(
                    top: 10,
                    end: 11,
                    child: CircleAvatar(radius: 4, backgroundColor: AppColors.danger),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Round thumbnail of the fundus photo (or a placeholder color).
class FundusAvatar extends StatelessWidget {
  final double size;
  final String? imagePath;
  const FundusAvatar({super.key, this.size = 44, this.imagePath});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.fundus,
        border: Border.all(color: AppColors.fundusRing, width: 3),
        image: _photo(imagePath),
      ),
    );
  }
}

DecorationImage? _photo(String? path) {
  final img = localImage(path);
  return img == null ? null : DecorationImage(image: img, fit: BoxFit.cover);
}

/// Five-segment severity scale (0 → 4).
class SeverityBar extends StatelessWidget {
  final int grade;
  final bool showNumbers;
  const SeverityBar({super.key, required this.grade, this.showNumbers = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(5, (i) {
        final active = i <= grade;
        final current = i == grade;
        return Expanded(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: showNumbers && current ? 12 : (showNumbers ? 8 : 6),
                  decoration: BoxDecoration(
                    color: active ? Severity.of(i).bar : AppColors.track,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                if (showNumbers) ...[
                  const SizedBox(height: 6),
                  Text(
                    '$i',
                    style: TextStyle(
                      fontSize: AppText.caption,
                      fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                      color: current ? AppColors.ink : AppColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }),
    );
  }
}

/// Small colored pill with the grade name.
class SeverityChip extends StatelessWidget {
  final int grade;
  const SeverityChip({super.key, required this.grade});

  @override
  Widget build(BuildContext context) {
    final s = Severity.of(grade);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: s.soft, borderRadius: BorderRadius.circular(999)),
      child: Text(
        S.of(context).t(s.shortKey),
        style: TextStyle(fontSize: AppText.small, fontWeight: FontWeight.w600, color: s.ink),
      ),
    );
  }
}

/// One row in the scans list.
class ScanTile extends StatelessWidget {
  final ScanResult scan;
  final VoidCallback? onTap;
  const ScanTile({super.key, required this.scan, this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              FundusAvatar(imagePath: scan.imagePath),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t(scan.eye == Eye.left ? 'left_eye' : 'right_eye'),
                      style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(formatDate(scan.date, s.isArabic),
                        style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                  ],
                ),
              ),
              SeverityChip(grade: scan.grade),
              const SizedBox(width: 6),
              Icon(rtl ? Icons.chevron_left : Icons.chevron_right,
                  size: 20, color: const Color(0xFF8A9AA6)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Simple drawing of a retina (used on Welcome and Analyzing screens).
class FundusIllustration extends StatelessWidget {
  final double size;
  const FundusIllustration({super.key, this.size = 180});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _FundusPainter());
  }
}

class _FundusPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 180;
    canvas.scale(k);
    const c = Offset(90, 90);
    canvas.drawCircle(c, 86, Paint()..color = AppColors.fundus);
    canvas.drawCircle(
        c,
        86,
        Paint()
          ..color = const Color(0xFFC9764A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
    canvas.drawCircle(const Offset(62, 88), 16, Paint()..color = const Color(0xFFF8DDB0));

    final vessel = Paint()
      ..color = const Color(0xFFA9432A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final paths = [
      [62.0, 80.0, 90.0, 60.0, 120.0, 50.0, 160.0, 52.0],
      [62.0, 82.0, 95.0, 40.0, 120.0, 30.0, 140.0, 22.0],
      [62.0, 96.0, 92.0, 116.0, 124.0, 126.0, 160.0, 124.0],
      [62.0, 94.0, 96.0, 136.0, 116.0, 150.0, 138.0, 160.0],
      [60.0, 88.0, 40.0, 70.0, 30.0, 60.0, 18.0, 62.0],
      [60.0, 90.0, 40.0, 108.0, 30.0, 118.0, 20.0, 120.0],
    ];
    for (final p in paths) {
      canvas.drawPath(
        Path()
          ..moveTo(p[0], p[1])
          ..cubicTo(p[2], p[3], p[4], p[5], p[6], p[7]),
        vessel,
      );
    }
    canvas.drawCircle(const Offset(118, 92), 7, Paint()..color = const Color(0xFFC25E3A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// "12 Nov 2026" / "12 نوفمبر 2026" without extra packages.
String formatDate(DateTime d, bool arabic) {
  const en = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const ar = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
  ];
  final m = (arabic ? ar : en)[d.month - 1];
  return '${d.day} $m ${d.year}';
}

String monthYear(DateTime d, bool arabic) {
  final parts = formatDate(d, arabic).split(' ');
  return '${parts[1]} ${parts[2]}';
}

/// Strip showing which patient a doctor is working on, so a scan never
/// ends up in the wrong file.
class PatientBanner extends StatelessWidget {
  final String name;
  const PatientBanner({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFDCE6)),
      ),
      child: Row(
        children: [
          const Icon(Icons.person, size: 20, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700, color: AppColors.primaryDark)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Motion helpers. All of them switch off when the phone's
// "remove animations" accessibility setting is on.
// ---------------------------------------------------------------------------

bool reduceMotion(BuildContext context) => MediaQuery.of(context).disableAnimations;

/// Fades and slides a list item in. Items further down start a little later,
/// so a list appears one row after another. Plays once per item.
class FadeSlideIn extends StatelessWidget {
  final int index;
  final Widget child;
  const FadeSlideIn({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    final delay = (index.clamp(0, 8)) * 60; // ms, capped so long lists don't drag
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + delay),
      curve: Interval(delay / (260 + delay), 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child),
      ),
    );
  }
}

/// Grey placeholder shapes with a moving shine, shown while data loads.
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))
    ..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: c,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) => LinearGradient(
          begin: Alignment(-1 - 2 + 4 * c.value, 0),
          end: Alignment(1 - 2 + 4 * c.value, 0),
          colors: const [Color(0xFFE6ECF0), Color(0xFFF6F9FB), Color(0xFFE6ECF0)],
          stops: const [0.35, 0.5, 0.65],
        ).createShader(rect),
        child: child,
      ),
    );
  }
}

/// A list of [count] card-shaped placeholders (avatar + two lines).
class SkeletonList extends StatelessWidget {
  final int count;
  const SkeletonList({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
              color: const Color(0xFFE6ECF0), borderRadius: BorderRadius.circular(6)),
        );
    return Shimmer(
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: AppTheme.card(radius: 14),
              child: Row(
                children: [
                  const CircleAvatar(radius: 22, backgroundColor: Color(0xFFE6ECF0)),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [bar(140, 14), const SizedBox(height: 8), bar(90, 12)],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Patient's first letter in a circle. The same patient's avatar on the list
/// and on their page "flies" between the two screens (Hero animation).
class PatientAvatar extends StatelessWidget {
  final String patientId;
  final String name;
  final double radius;
  /// false where the same patient could show twice on one screen
  final bool hero;
  const PatientAvatar(
      {super.key,
      required this.patientId,
      required this.name,
      this.radius = 22,
      this.hero = true});

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primarySoft,
      child: Text(initial,
          style: TextStyle(
              fontSize: radius * 0.8, fontWeight: FontWeight.w700, color: AppColors.primary)),
    );
    if (!hero) return avatar;
    return Hero(
      tag: 'patient-avatar-$patientId',
      // Material keeps the letter styled correctly while it flies
      child: Material(type: MaterialType.transparency, child: avatar),
    );
  }
}

/// Colored header at the top of a main screen (greeting, title...).
/// It runs under the status bar, so the clock and battery turn white.
/// Content below can overlap its rounded bottom edge (see [overlap]).
class HeaderBand extends StatelessWidget {
  final Widget child;
  /// Extra space at the bottom for cards that sit half over the band.
  final double overlap;
  const HeaderBand({super.key, required this.child, this.overlap = 0});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(20, top + 14, 20, 22 + overlap),
        decoration: const BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: IconTheme.merge(
            data: const IconThemeData(color: Colors.white),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Greeting used inside a [HeaderBand]: small "Hello", big name, today's date.
class HeaderGreeting extends StatelessWidget {
  final String title;
  const HeaderGreeting({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    const soft = Color(0xFFCFE6EE);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.t('hello'), style: const TextStyle(fontSize: AppText.small, color: soft)),
        Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontSize: AppText.headline, fontWeight: FontWeight.w700, color: Colors.white)),
        Text(formatDate(DateTime.now(), s.isArabic),
            style: const TextStyle(fontSize: AppText.small, color: soft)),
      ],
    );
  }
}

/// Layout for the patient's main tabs (History, Learn, Profile):
/// colored header with an icon and the title, then the content.
class TabPage extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  const TabPage({super.key, required this.title, required this.icon, required this.children});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false, // the colored header runs under the status bar
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          HeaderBand(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: AppText.display,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
