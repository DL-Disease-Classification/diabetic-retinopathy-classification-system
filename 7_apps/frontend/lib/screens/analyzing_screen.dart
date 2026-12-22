import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/api_service.dart';
import '../services/link_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'capture_screen.dart';
import 'review_screen.dart';

class AnalyzingScreen extends StatefulWidget {
  final XFile image;
  final Uint8List preview;
  final Eye eye;
  final PatientLink patient;
  const AnalyzingScreen(
      {super.key,
      required this.image,
      required this.preview,
      required this.eye,
      required this.patient});

  @override
  State<AnalyzingScreen> createState() => _AnalyzingScreenState();
}

class _AnalyzingScreenState extends State<AnalyzingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController scan =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
        ..repeat(reverse: true);

  int step = 0; // 0 quality, 1 lesions, 2 grading
  Timer? stepTimer;
  String? errorKey;
  bool retake = false; // the photo is the problem: ask for another one
  bool cancelled = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      errorKey = null;
      retake = false;
      step = 0;
    });
    // Visual progress only — the real work is the API call.
    stepTimer?.cancel();
    stepTimer = Timer.periodic(const Duration(milliseconds: 900), (t) {
      if (step < 2) setState(() => step++);
    });

    try {
      final result = await ApiService.analyze(widget.image, widget.eye);
      if (!mounted || cancelled) return;
      // Nothing is saved yet: the doctor reviews and confirms first.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
            builder: (_) => ReviewScreen(patient: widget.patient, scan: result)),
      );
    } on UnusablePhotoException catch (e) {
      _fail(e.key, retake: true);
    } on ApiException catch (e) {
      _fail(e.key, retake: e.retake);
    } catch (_) {
      _fail('api_err_server');
    } finally {
      stepTimer?.cancel();
    }
  }

  void _fail(String key, {bool retake = false}) {
    if (!mounted || cancelled) return;
    setState(() {
      errorKey = key;
      this.retake = retake;
    });
  }

  /// Back to choosing a photo, for the same patient.
  void _newPhoto() => Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => CaptureScreen(patient: widget.patient)),
      );

  @override
  void dispose() {
    scan.dispose();
    stepTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final progress = errorKey != null ? 0.0 : (step + 1) / 3 * 0.9;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: Column(
            children: [
              PatientBanner(name: widget.patient.name),
              const SizedBox(height: 32),
              // Image with moving scan line
              Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 6),
                  boxShadow: const [
                    BoxShadow(color: Color(0x1F0F1E2B), blurRadius: 24, offset: Offset(0, 8)),
                  ],
                ),
                child: ClipOval(
                  child: Stack(
                    children: [
                      Positioned.fill(child: Image.memory(widget.preview, fit: BoxFit.cover)),
                      if (errorKey == null)
                        AnimatedBuilder(
                          animation: scan,
                          builder: (_, __) => Positioned(
                            left: 0,
                            right: 0,
                            top: 20 + scan.value * 190,
                            child: Container(
                              height: 3,
                              decoration: const BoxDecoration(
                                color: Color(0xFF5FD3F3),
                                boxShadow: [
                                  BoxShadow(
                                      color: Color(0x995FD3F3), blurRadius: 12, spreadRadius: 4),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 40),

              if (errorKey != null) ...[
                Icon(retake ? Icons.no_photography_outlined : Icons.error_outline,
                    color: retake ? const Color(0xFF8A5300) : AppColors.danger, size: 32),
                const SizedBox(height: 8),
                Text(s.t(retake ? 'retake_title' : 'error_title'),
                    style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(s.t(errorKey!),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: AppText.body, height: 1.5, color: AppColors.muted)),
              ] else ...[
                Text(s.t('analyzing'),
                    style: const TextStyle(fontSize: AppText.headline, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(s.t('analyzing_sub'),
                    style: const TextStyle(fontSize: AppText.body, color: AppColors.muted)),
                const SizedBox(height: 28),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: progress),
                    duration: const Duration(milliseconds: 500),
                    builder: (_, v, __) => LinearProgressIndicator(
                      value: v,
                      minHeight: 8,
                      backgroundColor: AppColors.border,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: AppTheme.card(radius: 16),
                  child: Column(
                    children: [
                      _StepRow(label: s.t('step_quality'), state: _stateFor(0)),
                      const Divider(height: 1, color: Color(0xFFEEF2F5)),
                      _StepRow(label: s.t('step_lesions'), state: _stateFor(1)),
                      const Divider(height: 1, color: Color(0xFFEEF2F5)),
                      _StepRow(label: s.t('step_grade'), state: _stateFor(2)),
                    ],
                  ),
                ),
              ],

              const Spacer(),
              if (errorKey != null)
                ElevatedButton(
                  onPressed: retake ? _newPhoto : _run,
                  child: Text(s.t(retake ? 'retake_photo' : 'try_again')),
                ),
              TextButton(
                onPressed: () {
                  cancelled = true;
                  Navigator.of(context).pop();
                },
                child: Text(s.t('cancel')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _Step _stateFor(int i) =>
      i < step ? _Step.done : (i == step ? _Step.running : _Step.pending);
}

enum _Step { done, running, pending }

class _StepRow extends StatelessWidget {
  final String label;
  final _Step state;
  const _StepRow({required this.label, required this.state});

  @override
  Widget build(BuildContext context) {
    Widget icon;
    switch (state) {
      case _Step.done:
        icon = const CircleAvatar(
          radius: 13,
          backgroundColor: AppColors.success,
          child: Icon(Icons.check, size: 15, color: Colors.white),
        );
      case _Step.running:
        icon = const SizedBox(
          width: 26,
          height: 26,
          child: Padding(
            padding: EdgeInsets.all(2),
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: AppColors.primary,
              backgroundColor: Color(0xFFCFE3EA),
            ),
          ),
        );
      case _Step.pending:
        icon = Container(
          width: 26,
          height: 26,
          padding: const EdgeInsets.all(2),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.inputBorder, width: 2),
            ),
          ),
        );
    }
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              fontSize: AppText.body,
              fontWeight: state == _Step.running ? FontWeight.w600 : FontWeight.w500,
              color: state == _Step.pending ? AppColors.muted : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
