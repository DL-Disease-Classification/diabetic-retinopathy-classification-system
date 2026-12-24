import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n/app_strings.dart';
import '../models/scan_result.dart';
import '../services/link_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'analyzing_screen.dart';

/// Doctor takes / picks a fundus photo for one patient.
/// The patient is fixed before anything else, and shown at the top.
class CaptureScreen extends StatefulWidget {
  final PatientLink patient;
  const CaptureScreen({super.key, required this.patient});

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  Eye? eye; // no default: the doctor must choose on purpose
  XFile? image;
  Uint8List? preview; // works on phones and the web
  final picker = ImagePicker();

  Future<void> _pick(ImageSource source) async {
    final x = await picker.pickImage(source: source, imageQuality: 95);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    if (!mounted) return;
    setState(() {
      image = x;
      preview = bytes;
    });
  }

  void _analyze() {
    final s = S.of(context);
    final missing = eye == null ? 'choose_eye_first' : (image == null ? 'pick_image_first' : null);
    if (missing != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t(missing))));
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => AnalyzingScreen(
          image: image!, preview: preview!, eye: eye!, patient: widget.patient),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                children: [
                  Row(
                    children: [
                      const BackSquareButton(),
                      const SizedBox(width: 12),
                      Text(s.t('new_scan'),
                          style: const TextStyle(fontSize: AppText.title, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  PatientBanner(name: widget.patient.name),
                  const SizedBox(height: 20),
                  Text(s.t('which_eye'),
                      style: const TextStyle(
                          fontSize: AppText.body, fontWeight: FontWeight.w600, color: AppColors.muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _EyeOption(
                        label: s.t('left_eye'),
                        selected: eye == Eye.left,
                        onTap: () => setState(() => eye = Eye.left),
                      ),
                      const SizedBox(width: 10),
                      _EyeOption(
                        label: s.t('right_eye'),
                        selected: eye == Eye.right,
                        onTap: () => setState(() => eye = Eye.right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Image preview box
                  Container(
                    height: 264,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFB8C7D1), width: 2),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 150,
                          height: 150,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.background,
                            border: Border.all(color: const Color(0xFFDCE3E8), width: 2),
                            image: image != null
                                ? DecorationImage(image: MemoryImage(preview!), fit: BoxFit.cover)
                                : null,
                          ),
                          child: image == null
                              ? const Icon(Icons.image_outlined,
                                  size: 40, color: AppColors.primary)
                              : null,
                        ),
                        if (image == null) ...[
                          const SizedBox(height: 12),
                          Text(s.t('no_image'),
                              style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(s.t('image_types'),
                              style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pick(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined, size: 18),
                          label: Text(s.t('camera')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pick(ImageSource.gallery),
                          icon: const Icon(Icons.upload_outlined, size: 18),
                          label: Text(s.t('gallery')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Tips
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: AppTheme.card(radius: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.t('tips_title'),
                            style: const TextStyle(fontSize: AppText.body, fontWeight: FontWeight.w700)),
                        for (final k in ['tip1', 'tip2', 'tip3'])
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Row(
                              children: [
                                const Icon(Icons.check, size: 18, color: AppColors.success),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(s.t(k),
                                      style: const TextStyle(
                                          fontSize: AppText.body, color: Color(0xFF3C5361))),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: ElevatedButton(
                // looks disabled until eye + image are chosen, but still
                // tappable so it can say what's missing
                style: (eye == null || image == null)
                    ? ElevatedButton.styleFrom(backgroundColor: const Color(0xFF9DBFCB))
                    : null,
                onPressed: _analyze,
                child: Text(s.t('analyze')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EyeOption extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _EyeOption({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? AppColors.primarySoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.inputBorder,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: AppText.bodyLarge,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.primaryDark : AppColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
