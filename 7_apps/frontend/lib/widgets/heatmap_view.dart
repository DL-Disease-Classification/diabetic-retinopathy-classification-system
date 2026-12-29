import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// The photo as the model saw it, with the explanation heatmap on top and a
/// slider to fade the heatmap in and out. Shown to the doctor while reviewing.
class HeatmapView extends StatefulWidget {
  final Uint8List photo;
  final Uint8List heatmap; // transparent layer, same size as the photo
  final bool demo; // the heatmap is made up (mock service)
  const HeatmapView({super.key, required this.photo, required this.heatmap, this.demo = false});

  @override
  State<HeatmapView> createState() => _HeatmapViewState();
}

class _HeatmapViewState extends State<HeatmapView> {
  double strength = 0.6;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.card(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.t('heatmap_title'),
              style: const TextStyle(fontSize: AppText.bodyLarge, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(s.t(widget.demo ? 'heatmap_sub_demo' : 'heatmap_sub'),
              style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          const SizedBox(height: 12),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.memory(widget.photo, fit: BoxFit.cover, gaplessPlayback: true),
                      Opacity(
                        opacity: strength,
                        child:
                            Image.memory(widget.heatmap, fit: BoxFit.cover, gaplessPlayback: true),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(s.t('heatmap_photo'),
                  style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
              Expanded(
                child: Slider(
                  value: strength,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setState(() => strength = v),
                ),
              ),
              Text(s.t('heatmap_full'),
                  style: const TextStyle(fontSize: AppText.small, color: AppColors.muted)),
            ],
          ),
        ],
      ),
    );
  }
}
