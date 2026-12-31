import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'package:localyt_music/services/fine_volume_controller.dart';
import 'package:localyt_music/theme/app_palette.dart';

/// 音量の微調整を開くボタン。端末の音量から下げている間は色を付ける。
class FineVolumeButton extends StatelessWidget {
  const FineVolumeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final FineVolumeController volume = FineVolumeController.instance;
    return ListenableBuilder(
      listenable: volume,
      builder: (context, _) => IconButton(
        tooltip: '音量の微調整: ${volume.label}',
        icon: Icon(
          Symbols.volume_down_rounded,
          size: 24,
          color: volume.steps == 0 ? null : palette.accent,
        ),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (context) => const FineVolumeSheet(),
        ),
      ),
    );
  }
}

/// 端末の音量ボタンの段の間を埋める、細かい音量調整。
/// バーで大まかに、両脇のボタンで1段(0.5 dB)ずつ動かす。
class FineVolumeSheet extends StatelessWidget {
  const FineVolumeSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final FineVolumeController volume = FineVolumeController.instance;
    const int max = FineVolumeController.maxSteps;

    return ListenableBuilder(
      listenable: volume,
      builder: (context, _) {
        final int steps = volume.steps;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '音量の微調整',
                      style: AppFonts.displayStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                  Text(
                    volume.label,
                    style: AppFonts.monoStyle(
                      fontSize: 15,
                      color: palette.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '端末の音量を基準に、0.5 dB刻みで小さくします。'
                '端末の音量を少し大きめにしてから下げると、ちょうどよく合わせられます。',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: palette.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton(
                    tooltip: '少し小さく',
                    icon: const Icon(Symbols.remove_rounded),
                    onPressed: steps < max
                        ? () => volume.setSteps(steps + 1)
                        : null,
                  ),
                  Expanded(
                    // 右端が端末の音量のまま、左へ動かすほど小さくなる
                    child: Slider(
                      value: (max - steps).toDouble(),
                      max: max.toDouble(),
                      divisions: max,
                      semanticFormatterCallback: (value) =>
                          FineVolumeController.labelFor(max - value.round()),
                      onChanged: (value) =>
                          volume.setSteps(max - value.round()),
                    ),
                  ),
                  IconButton(
                    tooltip: '少し大きく',
                    icon: const Icon(Symbols.add_rounded),
                    onPressed: steps > 0
                        ? () => volume.setSteps(steps - 1)
                        : null,
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: steps == 0 ? null : () => volume.setSteps(0),
                  child: const Text('端末の音量に戻す'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
