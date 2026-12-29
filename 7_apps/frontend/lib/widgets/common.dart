import 'dart:math' as math;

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

/// Colored square with an icon, at the start of a card's title.
class SectionIcon extends StatelessWidget {
  final IconData icon;
  final SectionStyle style;
  const SectionIcon(this.icon, this.style, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration:
            BoxDecoration(color: style.soft, borderRadius: BorderRadius.circular(13)),
        child: Icon(icon, size: 24, color: style.ink),
      );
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
                  height: current ? 12 : 8,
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
      elevation: AppTheme.elevation,
      shadowColor: AppTheme.shadow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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

/// Simple drawing of a retina (used on the pages before signing in).
class FundusIllustration extends StatelessWidget {
  final double size;
  const FundusIllustration({super.key, this.size = 180});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _FundusPainter());
  }
}

/// A retina seen through an eye camera. Drawn on a 200 x 200 grid and scaled.
/// Made for a dark background (the marks around it are white).
class _FundusPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    const c = Offset(100, 100);
    const r = 80.0;
    final disk = Rect.fromCircle(center: c, radius: r);

    // Camera marks around the retina, a longer one every 45 degrees
    for (var i = 0; i < 72; i++) {
      final a = i * math.pi / 36;
      final long = i % 9 == 0;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        c + dir * (long ? 89 : 93),
        c + dir * 97,
        Paint()
          ..color = long ? const Color(0xCCFFFFFF) : const Color(0x59FFFFFF)
          ..strokeWidth = long ? 1.6 : 0.9
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.save();
    canvas.clipPath(Path()..addOval(disk));
    canvas.drawRect(
      disk,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.15, -0.1),
          radius: 0.62,
          colors: [Color(0xFFF6B889), Color(0xFFE58B5C), Color(0xFFBF5B36), Color(0xFF8A3621)],
          stops: [0, 0.4, 0.8, 1],
        ).createShader(disk),
    );

    // Macula: the darker spot used for sharp sight
    final macula = Rect.fromCircle(center: const Offset(128, 101), radius: 20);
    canvas.drawOval(
      macula,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xB37A2C18), Color(0x007A2C18)],
        ).createShader(macula),
    );

    // Vessels: x, y of the start, two control points and the end, then width
    const vessels = [
      [66.0, 96.0, 72.0, 60.0, 108.0, 46.0, 150.0, 62.0, 3.4],
      [66.0, 101.0, 74.0, 136.0, 106.0, 150.0, 152.0, 132.0, 3.4],
      [86.0, 64.0, 92.0, 48.0, 104.0, 36.0, 118.0, 26.0, 2.0],
      [114.0, 55.5, 126.0, 46.0, 138.0, 44.0, 156.0, 46.0, 1.8],
      [114.0, 55.5, 122.0, 66.0, 128.0, 70.0, 138.0, 76.0, 1.4],
      [86.0, 132.0, 90.0, 146.0, 100.0, 160.0, 114.0, 172.0, 2.0],
      [114.0, 140.0, 128.0, 148.0, 140.0, 152.0, 158.0, 150.0, 1.8],
      [114.0, 140.0, 120.0, 130.0, 127.0, 126.0, 136.0, 122.0, 1.4],
      [64.0, 96.0, 58.0, 74.0, 46.0, 60.0, 34.0, 52.0, 2.4],
      [64.0, 102.0, 56.0, 124.0, 46.0, 138.0, 36.0, 148.0, 2.4],
      [62.0, 99.0, 48.0, 96.0, 38.0, 97.0, 20.0, 104.0, 1.6],
      [150.0, 62.0, 160.0, 66.0, 168.0, 74.0, 176.0, 84.0, 1.8],
      [152.0, 132.0, 162.0, 127.0, 168.0, 120.0, 176.0, 110.0, 1.8],
    ];
    for (final v in vessels) {
      canvas.drawPath(
        Path()
          ..moveTo(v[0], v[1])
          ..cubicTo(v[2], v[3], v[4], v[5], v[6], v[7]),
        Paint()
          ..color = const Color(0xFF9A3322)
          ..style = PaintingStyle.stroke
          ..strokeWidth = v[8]
          ..strokeCap = StrokeCap.round,
      );
    }

    // Optic disc: the bright spot the vessels come out of
    canvas.drawCircle(const Offset(65, 99), 13, Paint()..color = const Color(0xFFF9D9A0));
    canvas.drawCircle(const Offset(66, 99), 6, Paint()..color = const Color(0xFFFFF3D6));
    canvas.restore();

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0x40FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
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
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        ),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            PositionedDirectional(
              end: -46,
              top: top - 56,
              child: CustomPaint(size: const Size.square(220), painter: _RetinaLinesPainter()),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, top + 14, 20, 22 + overlap),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: IconTheme.merge(
                  data: const IconThemeData(color: Colors.white),
                  child: child,
                ),
              ),
            ),
          ],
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
  static const double _overlap = 46;

  final String title;
  final IconData icon;
  final List<Widget> children;

  /// The first card sits half over the header.
  final bool overlap;
  const TabPage(
      {super.key,
      required this.title,
      required this.icon,
      required this.children,
      this.overlap = false});

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return SafeArea(
      top: false, // the colored header runs under the status bar
      child: ListView(
        padding: EdgeInsets.only(bottom: overlap ? 0 : 24),
        children: [
          // One column, so the part over the header can be tapped too
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          HeaderBand(
            overlap: overlap ? _overlap : 0,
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
          if (overlap)
            Transform.translate(offset: const Offset(0, -_overlap), child: content)
          else ...[
            const SizedBox(height: 18),
            content,
          ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Thin lines of a retina (rim, optic disc, vessels) in the header's corner.
class _RetinaLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 220);
    final p = Paint()
      ..color = const Color(0x33FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(const Offset(110, 110), 106, p);
    canvas.drawCircle(const Offset(110, 110), 74, p);
    canvas.drawCircle(const Offset(82, 110), 15, p);
    final vessels = Path()
      ..moveTo(82, 95)
      ..cubicTo(86, 66, 110, 48, 146, 46)
      ..moveTo(82, 125)
      ..cubicTo(86, 154, 110, 172, 146, 174)
      ..moveTo(97, 74)
      ..cubicTo(104, 60, 106, 48, 104, 36)
      ..moveTo(97, 146)
      ..cubicTo(104, 160, 106, 172, 104, 184)
      ..moveTo(118, 55)
      ..cubicTo(130, 62, 140, 66, 156, 66)
      ..moveTo(118, 165)
      ..cubicTo(130, 158, 140, 154, 156, 154);
    canvas.drawPath(vessels, p);
  }

  @override
  bool shouldRepaint(_RetinaLinesPainter old) => false;
}
