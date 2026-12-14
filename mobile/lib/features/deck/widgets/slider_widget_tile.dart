import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/deck/widgets/slider_magnifier_overlay.dart';

class SliderWidgetTile extends StatefulWidget {
  const SliderWidgetTile({
    super.key,
    required this.item,
    required this.client,
    this.editMode = false,
    this.compact = false,
    this.surfaceColor,
    this.onTapEdit,
    this.onDelete,
    this.onTapMagnify,
  });

  final DeckButton item;
  final DeskClient client;
  final bool editMode;
  final bool compact;
  final Color? surfaceColor;
  final VoidCallback? onTapEdit;
  final VoidCallback? onDelete;
  final void Function(Rect globalRect)? onTapMagnify;

  @override
  State<SliderWidgetTile> createState() => _SliderWidgetTileState();
}

class _SliderWidgetTileState extends State<SliderWidgetTile> {
  Timer? _throttleTimer;
  VoidCallback? _pendingSend;
  int? _localOverride;
  double? _dragValue;
  OverlayEntry? _liveLoupe;

  @override
  void dispose() {
    _removeLiveLoupe();
    _throttleTimer?.cancel();
    super.dispose();
  }

  void _removeLiveLoupe() {
    _liveLoupe?.remove();
    _liveLoupe = null;
  }

  Rect _currentRect() {
    final box = context.findRenderObject() as RenderBox?;
    return box != null && box.hasSize
        ? (box.localToGlobal(Offset.zero) & box.size)
        : const Rect.fromLTWH(200, 120, 160, 60);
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
    _throttleTimer = Timer(const Duration(milliseconds: 80), () {
      final fn = _pendingSend;
      _pendingSend = null;
      fn?.call();
    });
  }

  void _handleCompactTap() {
    HapticFeedback.selectionClick();
    widget.onTapMagnify?.call(_currentRect());
  }

  Widget _buildFillSlider({
    required Color accent,
    required IconData icon,
    required String subtitle,
    required int value,
    required ValueChanged<int> onChanged,
    required ValueChanged<int> onChangeEnd,
    VoidCallback? onIconTap,
  }) {
    final isVertical = widget.item.isVerticalSlider;
    final ratio = (value.clamp(0, 100)) / 100.0;
    final disableDrag = widget.editMode;

    return RepaintBoundary(
      child: Material(
        color: widget.surfaceColor != null
            ? widget.surfaceColor!.withAlpha(widget.compact ? 196 : 220)
            : (widget.compact
                ? const Color(0xBD141923)
                : const Color(0xD9141923)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(widget.compact ? 10 : 14),
          side: BorderSide(
            color: (widget.editMode || widget.compact) ? accent : AppColors.border,
            width: (widget.editMode || widget.compact) ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final extent = isVertical
                    ? (constraints.maxHeight <= 1 ? 1.0 : constraints.maxHeight)
                    : (constraints.maxWidth <= 1 ? 1.0 : constraints.maxWidth);

                void startRelativeDrag() {
                  HapticFeedback.selectionClick();
                  _dragValue = value.toDouble();
                  if (widget.compact) {
                    _removeLiveLoupe();
                    _liveLoupe = insertLiveSliderMagnifier(
                      context: context,
                      item: widget.item,
                      client: widget.client,
                      anchorRect: _currentRect(),
                      surfaceColor: widget.surfaceColor,
                    );
                  }
                }

                void updateRelativeDrag(double delta) {
                  final effectiveExtent =
                      widget.compact ? (extent * 1.5).clamp(140.0, 320.0) : extent;
                  final next =
                      ((_dragValue ?? value.toDouble()) +
                              (delta / effectiveExtent) * 100.0)
                          .clamp(0.0, 100.0);
                  _dragValue = next;
                  onChanged(next.round());
                }

                void endRelativeDrag() {
                  _removeLiveLoupe();
                  final current = _dragValue;
                  _dragValue = null;
                  if (current == null) return;
                  onChangeEnd(current.round().clamp(0, 100));
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.editMode
                      ? widget.onTapEdit
                      : (widget.compact ? _handleCompactTap : null),
                  onHorizontalDragStart: disableDrag || isVertical
                      ? null
                      : (_) => startRelativeDrag(),
                  onHorizontalDragUpdate: disableDrag || isVertical
                      ? null
                      : (d) => updateRelativeDrag(d.delta.dx),
                  onHorizontalDragEnd: disableDrag || isVertical
                      ? null
                      : (_) => endRelativeDrag(),
                  onHorizontalDragCancel:
                      disableDrag || isVertical ? null : endRelativeDrag,
                  onVerticalDragStart: disableDrag || !isVertical
                      ? null
                      : (_) => startRelativeDrag(),
                  onVerticalDragUpdate: disableDrag || !isVertical
                      ? null
                      : (d) => updateRelativeDrag(-d.delta.dy),
                  onVerticalDragEnd: disableDrag || !isVertical
                      ? null
                      : (_) => endRelativeDrag(),
                  onVerticalDragCancel:
                      disableDrag || !isVertical ? null : endRelativeDrag,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Align(
                        alignment: isVertical
                            ? Alignment.bottomCenter
                            : Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: isVertical ? 1.0 : ratio,
                          heightFactor: isVertical ? ratio : 1.0,
                          child: Container(
                            decoration: BoxDecoration(
                              color: accent.withAlpha(72),
                              border: Border(
                                top: isVertical
                                    ? BorderSide(color: accent, width: 2.5)
                                    : BorderSide.none,
                                right: !isVertical
                                    ? BorderSide(color: accent, width: 2.5)
                                    : BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (widget.compact)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: isVertical
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        subtitle,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: accent,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Icon(icon, size: 18, color: accent),
                                    ],
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(icon, size: 17, color: accent),
                                      const SizedBox(width: 6),
                                      Text(
                                        subtitle,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: accent,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        )
                      else if (isVertical)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 10),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                subtitle,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                              InkWell(
                                onTap: widget.editMode ? null : onIconTap,
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: const Color(0xAA0B0E14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(icon, size: 19, color: accent),
                                ),
                              ),
                              Text(
                                widget.item.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            children: [
                              InkWell(
                                onTap: widget.editMode ? null : onIconTap,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: const Color(0xAA0B0E14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(icon, size: 20, color: accent),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  widget.item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            if (widget.editMode && widget.onDelete != null)
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: widget.onDelete,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: AppColors.accentRed,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = parseHexColor(widget.item.colorHex);
    final kind = widget.item.sliderKind;

    if (kind == 'master_volume') {
      return ValueListenableBuilder<VolumeState>(
        valueListenable: widget.client.volumeState,
        builder: (_, vol, _) {
          return _buildFillSlider(
            accent: vol.muted ? AppColors.accentAmber : accent,
            icon: vol.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            subtitle: vol.muted ? 'Mute' : '${vol.level}%',
            value: vol.level,
            onIconTap: () => widget.client.triggerButton('vol_mute'),
            onChanged: (target) {
              _localOverride = target;
              widget.client.volumeState.value =
                  VolumeState(level: target, muted: vol.muted);
              _throttledSend(() => widget.client.setVolume(target));
            },
            onChangeEnd: (target) {
              _localOverride = null;
              _throttledSend(
                () => widget.client.setVolume(target),
                immediate: true,
              );
            },
          );
        },
      );
    }

    return ValueListenableBuilder<MixerState>(
      valueListenable: widget.client.mixerState,
      builder: (_, mixer, _) {
        if (kind == 'monitor_brightness') {
          final idx = widget.item.monitorIndex;
          final mon = mixer.monitors.cast<MonitorItem?>().firstWhere(
                (m) => m?.id == idx,
                orElse: () =>
                    mixer.monitors.isNotEmpty ? mixer.monitors.first : null,
              );
          final val = _localOverride ?? mon?.brightness ?? 50;
          return _buildFillSlider(
            accent: accent,
            icon: Icons.brightness_6_rounded,
            subtitle: '$val%',
            value: val,
            onIconTap: widget.client.fetchMixer,
            onChanged: (target) {
              setState(() => _localOverride = target);
              updateMonitorBrightnessState(widget.client, idx, target);
              _throttledSend(
                () => widget.client.setMonitorBrightness(idx, target),
              );
            },
            onChangeEnd: (target) {
              _localOverride = null;
              updateMonitorBrightnessState(widget.client, idx, target);
              _throttledSend(
                () => widget.client.setMonitorBrightness(idx, target),
                immediate: true,
              );
            },
          );
        }

        final targetApp = (widget.item.target ?? '').toLowerCase();
        final session = mixer.audioSessions.cast<AudioSessionItem?>().firstWhere(
              (s) =>
                  targetApp.isNotEmpty &&
                  (s!.id.toLowerCase().contains(targetApp) ||
                      s.name.toLowerCase().contains(targetApp)),
              orElse: () => mixer.audioSessions.isNotEmpty
                  ? mixer.audioSessions.first
                  : null,
            );
        final appId = session?.id ?? (widget.item.target ?? '');
        final val = _localOverride ?? session?.volume ?? 60;
        return _buildFillSlider(
          accent: accent,
          icon: Icons.tune_rounded,
          subtitle: '$val%',
          value: val,
          onIconTap: widget.client.fetchMixer,
          onChanged: (target) {
            setState(() => _localOverride = target);
            updateAppVolumeState(widget.client, appId, target);
            if (appId.isNotEmpty) {
              _throttledSend(() => widget.client.setAppVolume(appId, target));
            }
          },
          onChangeEnd: (target) {
            _localOverride = null;
            updateAppVolumeState(widget.client, appId, target);
            if (appId.isNotEmpty) {
              _throttledSend(
                () => widget.client.setAppVolume(appId, target),
                immediate: true,
              );
            }
          },
        );
      },
    );
  }
}
