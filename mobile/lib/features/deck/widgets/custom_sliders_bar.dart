import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

enum _SliderMode { master, apps, monitors }

class CustomSlidersBar extends StatefulWidget {
  const CustomSlidersBar({super.key, required this.client});

  final DeskClient client;

  @override
  State<CustomSlidersBar> createState() => _CustomSlidersBarState();
}

class _CustomSlidersBarState extends State<CustomSlidersBar> {
  _SliderMode _mode = _SliderMode.master;
  Timer? _throttleTimer;
  VoidCallback? _pendingSend;
  bool _loadingMixer = false;

  final Map<String, int> _localAppLevels = {};
  final Map<int, int> _localMonitorLevels = {};

  @override
  void dispose() {
    _throttleTimer?.cancel();
    super.dispose();
  }

  void _throttledSend(VoidCallback sendFn, {bool immediate = false}) {
    if (immediate) {
      _throttleTimer?.cancel();
      _pendingSend = null;
      sendFn();
      return;
    }
    _pendingSend = sendFn;
    if (_throttleTimer?.isActive ?? false) return;
    _throttleTimer = Timer(const Duration(milliseconds: 85), () {
      final fn = _pendingSend;
      _pendingSend = null;
      fn?.call();
    });
  }

  Future<void> _switchMode(_SliderMode next) async {
    setState(() => _mode = next);
    if (next != _SliderMode.master) {
      setState(() => _loadingMixer = true);
      await widget.client.fetchMixer();
      if (mounted) {
        setState(() {
          _loadingMixer = false;
          _localAppLevels.clear();
          _localMonitorLevels.clear();
        });
      }
    }
  }

  Widget _modeChip(_SliderMode mode, IconData icon, String label) {
    final active = _mode == mode;
    return InkWell(
      onTap: () => _switchMode(mode),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AppColors.accentBlue.withAlpha(38) : AppColors.bgElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? AppColors.accentBlue : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? AppColors.accentBlue : AppColors.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: active ? AppColors.accentBlue : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
        decoration: BoxDecoration(
          color: AppColors.bgSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _modeChip(_SliderMode.master, Icons.volume_up_rounded, 'Âm lượng'),
                const SizedBox(width: 6),
                _modeChip(_SliderMode.apps, Icons.tune_rounded, 'App Mixer'),
                const SizedBox(width: 6),
                _modeChip(_SliderMode.monitors, Icons.brightness_medium_rounded, 'Độ sáng PC'),
                const Spacer(),
                if (_mode != _SliderMode.master)
                  IconButton(
                    tooltip: 'Tải lại danh sách',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _switchMode(_mode),
                    icon: _loadingMixer
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, size: 17),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            if (_mode == _SliderMode.master) _buildMasterSlider(),
            if (_mode == _SliderMode.apps) _buildAppsSliders(),
            if (_mode == _SliderMode.monitors) _buildMonitorsSliders(),
          ],
        ),
      ),
    );
  }

  Widget _buildMasterSlider() {
    return ValueListenableBuilder<VolumeState>(
      valueListenable: widget.client.volumeState,
      builder: (context, vol, _) {
        return Row(
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => widget.client.triggerButton('vol_mute'),
              icon: Icon(
                vol.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: vol.muted ? AppColors.accentAmber : AppColors.accentBlue,
                size: 20,
              ),
            ),
            Expanded(
              child: Slider(
                value: vol.level.toDouble(),
                min: 0,
                max: 100,
                onChanged: (v) {
                  final target = v.round().clamp(0, 100);
                  widget.client.volumeState.value =
                      VolumeState(level: target, muted: vol.muted);
                  _throttledSend(() => widget.client.setVolume(target));
                },
                onChangeEnd: (v) => _throttledSend(
                  () => widget.client.setVolume(v.round().clamp(0, 100)),
                  immediate: true,
                ),
              ),
            ),
            SizedBox(
              width: 38,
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
    );
  }

  Widget _buildAppsSliders() {
    return ValueListenableBuilder<MixerState>(
      valueListenable: widget.client.mixerState,
      builder: (context, mixer, _) {
        if (mixer.audioSessions.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Không thấy app đang phát âm thanh trên Windows.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          );
        }
        return SizedBox(
          height: 82,
          child: ListView.builder(
            itemCount: mixer.audioSessions.length,
            itemBuilder: (context, idx) {
              final s = mixer.audioSessions[idx];
              final level = _localAppLevels[s.id] ?? s.volume;
              return Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: level.toDouble(),
                      min: 0,
                      max: 100,
                      onChanged: (v) {
                        final target = v.round().clamp(0, 100);
                        setState(() => _localAppLevels[s.id] = target);
                        _throttledSend(() => widget.client.setAppVolume(s.id, target));
                      },
                      onChangeEnd: (v) => _throttledSend(
                        () => widget.client.setAppVolume(s.id, v.round().clamp(0, 100)),
                        immediate: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '$level%',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildMonitorsSliders() {
    return ValueListenableBuilder<MixerState>(
      valueListenable: widget.client.mixerState,
      builder: (context, mixer, _) {
        if (mixer.monitors.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Không tìm thấy màn hình hỗ trợ DDC/CI hoặc WMI.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          );
        }
        return SizedBox(
          height: 82,
          child: ListView.builder(
            itemCount: mixer.monitors.length,
            itemBuilder: (context, idx) {
              final m = mixer.monitors[idx];
              final level = _localMonitorLevels[m.id] ?? m.brightness;
              return Row(
                children: [
                  SizedBox(
                    width: 125,
                    child: Text(
                      m.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: level.toDouble(),
                      min: 0,
                      max: 100,
                      onChanged: (v) {
                        final target = v.round().clamp(0, 100);
                        setState(() => _localMonitorLevels[m.id] = target);
                        _throttledSend(
                          () => widget.client.setMonitorBrightness(m.id, target),
                        );
                      },
                      onChangeEnd: (v) => _throttledSend(
                        () => widget.client.setMonitorBrightness(
                          m.id,
                          v.round().clamp(0, 100),
                        ),
                        immediate: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '$level%',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
