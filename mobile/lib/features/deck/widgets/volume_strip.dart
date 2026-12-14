import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

class VolumeStrip extends StatefulWidget {
  const VolumeStrip({super.key, required this.client});

  final DeskClient client;

  @override
  State<VolumeStrip> createState() => _VolumeStripState();
}

class _VolumeStripState extends State<VolumeStrip> {
  Timer? _throttleTimer;
  int? _pendingLevel;

  @override
  void dispose() {
    _throttleTimer?.cancel();
    super.dispose();
  }

  void _onSliderChanged(double value) {
    final target = value.round().clamp(0, 100);
    _pendingLevel = target;
    widget.client.volumeState.value = VolumeState(
      level: target,
      muted: widget.client.volumeState.value.muted,
    );

    if (_throttleTimer?.isActive ?? false) return;
    _throttleTimer = Timer(const Duration(milliseconds: 80), () {
      final level = _pendingLevel;
      if (level != null) {
        widget.client.setVolume(level);
        _pendingLevel = null;
      }
    });
  }

  void _onSliderChangeEnd(double value) {
    _throttleTimer?.cancel();
    _pendingLevel = null;
    widget.client.setVolume(value.round().clamp(0, 100));
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.bgSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: ValueListenableBuilder<VolumeState>(
          valueListenable: widget.client.volumeState,
          builder: (context, vol, _) {
            return Row(
              children: [
                IconButton(
                  tooltip: vol.muted ? 'Bật tiếng' : 'Tắt tiếng',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.client.triggerButton('vol_mute'),
                  icon: Icon(
                    vol.muted
                        ? Icons.volume_off_rounded
                        : (vol.level > 50
                            ? Icons.volume_up_rounded
                            : Icons.volume_down_rounded),
                    color: vol.muted ? AppColors.accentAmber : AppColors.accentBlue,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.client.setVolume(vol.level - 5),
                  icon: const Icon(Icons.remove_rounded, size: 20),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                      activeTrackColor:
                          vol.muted ? AppColors.accentAmber : AppColors.accentBlue,
                      inactiveTrackColor: AppColors.bgElevated,
                      thumbColor: AppColors.textPrimary,
                    ),
                    child: Slider(
                      value: vol.level.toDouble(),
                      min: 0,
                      max: 100,
                      onChanged: _onSliderChanged,
                      onChangeEnd: _onSliderChangeEnd,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.client.setVolume(vol.level + 5),
                  icon: const Icon(Icons.add_rounded, size: 20),
                ),
                SizedBox(
                  width: 40,
                  child: Text(
                    '${vol.level}%',
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
