import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/platform/device_channel.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

class PullDownHeader extends StatefulWidget {
  const PullDownHeader({
    super.key,
    required this.isOpen,
    required this.onToggle,
    required this.isHostConnected,
    this.connectionPhase,
    required this.hostName,
    required this.deviceSettings,
    required this.onDeviceSettingsChanged,
    required this.onOpenSettings,
    this.isIdle = false,
    this.onToggleIdle,
    this.onDisconnect,
    this.onOpenConnect,
    this.controlsVisible = true,
    this.surfaceColor,
    this.borderColor,
  });

  final bool isOpen;
  final ValueChanged<bool> onToggle;
  final bool isHostConnected;
  final ValueNotifier<ConnectionPhase>? connectionPhase;
  final String hostName;
  final DeviceSettings deviceSettings;
  final ValueChanged<DeviceSettings> onDeviceSettingsChanged;
  final VoidCallback onOpenSettings;
  final bool isIdle;
  final VoidCallback? onToggleIdle;
  final VoidCallback? onDisconnect;
  final VoidCallback? onOpenConnect;
  final bool controlsVisible;
  final Color? surfaceColor;
  final Color? borderColor;

  @override
  State<PullDownHeader> createState() => _PullDownHeaderState();
}

class _PullDownHeaderState extends State<PullDownHeader> {
  double? _systemBrightness;

  @override
  void initState() {
    super.initState();
    if (widget.isOpen) _syncSystemBrightness();
  }

  @override
  void didUpdateWidget(covariant PullDownHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isOpen && widget.isOpen) {
      _syncSystemBrightness();
    } else if (oldWidget.deviceSettings.manualBrightness !=
        widget.deviceSettings.manualBrightness) {
      _systemBrightness = null;
    }
  }

  Future<void> _syncSystemBrightness() async {
    final sys = await DeviceChannel.getSystemBrightness();
    if (!mounted || sys == null) return;
    setState(() => _systemBrightness = sys.brightness);
  }

  static Color _phaseColor(ConnectionPhase phase) {
    switch (phase) {
      case ConnectionPhase.connected:
        return AppColors.accentGreen;
      case ConnectionPhase.connecting:
      case ConnectionPhase.reconnecting:
        return AppColors.accentAmber;
      case ConnectionPhase.unauthorized:
      case ConnectionPhase.disconnected:
        return AppColors.accentRed;
    }
  }

  Widget _buildStatusDot({double size = 7}) {
    if (!widget.isHostConnected || widget.connectionPhase == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: widget.isHostConnected
              ? AppColors.accentGreen
              : AppColors.textSecondary,
          shape: BoxShape.circle,
        ),
      );
    }
    return ValueListenableBuilder<ConnectionPhase>(
      valueListenable: widget.connectionPhase!,
      builder: (_, phase, _) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: _phaseColor(phase),
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  Future<void> _pickScreenTimeout(BuildContext context) async {
    final selected = await showDialog<ScreenTimeoutMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.border),
        ),
        title: const Row(
          children: [
            Icon(Icons.timer_outlined, color: AppColors.accentBlue, size: 20),
            SizedBox(width: 8),
            Text(
              'Thời gian giữ màn hình sáng',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ScreenTimeoutMode.values.map((mode) {
              final active = widget.deviceSettings.screenTimeout == mode;
              return ChoiceChip(
                label: Text(mode.fullLabel),
                selected: active,
                onSelected: (_) => Navigator.pop(ctx, mode),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
    if (selected != null) {
      widget.onDeviceSettingsChanged(
        widget.deviceSettings.copyWith(screenTimeout: selected),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAuto = widget.deviceSettings.autoBrightnessEnabled;
    final sliderValue = (isAuto && _systemBrightness != null)
        ? _systemBrightness!
        : widget.deviceSettings.manualBrightness.clamp(0.05, 1.0);
    final brightnessPct = (sliderValue * 100).round();

    final barBg = widget.surfaceColor?.withAlpha(242) ?? const Color(0xF2141923);
    final pillBg = widget.surfaceColor?.withAlpha(217) ?? const Color(0xD9141923);
    final barBorder = widget.borderColor ?? AppColors.border;

    return Stack(
      children: [
        if (widget.isOpen)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onToggle(false),
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) < -150) {
                  widget.onToggle(false);
                }
              },
              child: const ColoredBox(color: Color(0x55000000)),
            ),
          ),
        if (!widget.isOpen)
          Positioned(
            top: 22,
            left: 120,
            right: 120,
            height: 30,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) > 100) {
                  widget.onToggle(true);
                }
              },
            ),
          ),
        if (!widget.isOpen)
          Positioned(
            top: 12,
            right: 14,
            child: IgnorePointer(
              ignoring: !widget.controlsVisible,
              child: AnimatedOpacity(
                opacity: widget.controlsVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!widget.isHostConnected &&
                        widget.onOpenConnect != null) ...[
                      Material(
                        color: const Color(0xD9141923),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        child: InkWell(
                          onTap: widget.onOpenConnect,
                          borderRadius: BorderRadius.circular(18),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 11, vertical: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.link_rounded,
                                    size: 15, color: AppColors.accentBlue),
                                SizedBox(width: 6),
                                Text(
                                  'Kết nối PC',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Material(
                      color: pillBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: barBorder),
                      ),
                      child: InkWell(
                        onTap: () => widget.onToggle(true),
                        borderRadius: BorderRadius.circular(18),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildStatusDot(),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.menu_rounded,
                                size: 16,
                                color: AppColors.textPrimary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          top: widget.isOpen ? 0 : -92,
          left: 0,
          right: 0,
          child: RepaintBoundary(
            child: Container(
              height: 60,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: barBg,
                border: Border(bottom: BorderSide(color: barBorder)),
              ),
              child: Row(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildStatusDot(size: 8),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            widget.hostName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 24,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: AppColors.border,
                  ),
                  IconButton(
                    tooltip: isAuto
                        ? 'Auto độ sáng: BẬT'
                        : 'Auto độ sáng: TẮT',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      final nextAuto = !isAuto;
                      widget.onDeviceSettingsChanged(
                        widget.deviceSettings.copyWith(
                          autoBrightnessEnabled: nextAuto,
                          manualBrightness: nextAuto
                              ? null
                              : (_systemBrightness ??
                                  widget.deviceSettings.manualBrightness),
                        ),
                      );
                      if (nextAuto) {
                        Future.delayed(
                          const Duration(milliseconds: 120),
                          _syncSystemBrightness,
                        );
                      }
                    },
                    icon: Icon(
                      isAuto
                          ? Icons.brightness_auto_rounded
                          : Icons.brightness_6_rounded,
                      size: 20,
                      color: isAuto
                          ? AppColors.accentAmber
                          : AppColors.textSecondary,
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 7),
                        overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 14),
                        activeTrackColor: isAuto
                            ? AppColors.accentAmber
                            : AppColors.accentBlue,
                        inactiveTrackColor: AppColors.bgElevated,
                        thumbColor: isAuto
                            ? AppColors.accentAmber
                            : AppColors.accentBlue,
                      ),
                      child: Slider(
                        value: sliderValue,
                        min: 0.05,
                        max: 1.0,
                        onChanged: (v) {
                          _systemBrightness = null;
                          widget.onDeviceSettingsChanged(
                            widget.deviceSettings.copyWith(
                              autoBrightnessEnabled: false,
                              manualBrightness: v,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      isAuto ? 'Auto' : '$brightnessPct%',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isAuto
                            ? AppColors.accentAmber
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: AppColors.bgElevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: widget.deviceSettings.screenTimeout !=
                                ScreenTimeoutMode.system
                            ? AppColors.accentBlue.withAlpha(140)
                            : AppColors.border,
                      ),
                    ),
                    child: InkWell(
                      onTap: () => _pickScreenTimeout(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              size: 15,
                              color: AppColors.accentBlue,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              widget.deviceSettings.screenTimeout.shortLabel,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  if (widget.isHostConnected && widget.onToggleIdle != null)
                    IconButton(
                      tooltip: widget.isIdle
                          ? 'Mở Full Deck'
                          : 'Thu gọn về Deck',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        widget.onToggle(false);
                        widget.onToggleIdle!();
                      },
                      icon: Icon(
                        widget.isIdle
                            ? Icons.grid_view_rounded
                            : Icons.schedule_rounded,
                        size: 19,
                        color: AppColors.accentBlue,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Cài đặt',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      widget.onToggle(false);
                      widget.onOpenSettings();
                    },
                    icon: const Icon(Icons.settings_rounded, size: 20),
                  ),
                  if (widget.isHostConnected && widget.onDisconnect != null)
                    IconButton(
                      tooltip: 'Ngắt kết nối',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        widget.onToggle(false);
                        widget.onDisconnect!();
                      },
                      icon: const Icon(
                        Icons.logout_rounded,
                        size: 19,
                        color: AppColors.accentRed,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
