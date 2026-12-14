import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/home/widgets/idle_cluster_preview.dart';
import 'package:deskdeck_mobile/features/home/widgets/theme_picker_card.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: AppColors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 17, color: AppColors.accentBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class DeckSettingsPanel extends StatelessWidget {
  const DeckSettingsPanel({
    super.key,
    required this.standby,
    required this.device,
    required this.onStandbyChanged,
    required this.onDeviceChanged,
  });

  final StandbyPreferences standby;
  final DeviceSettings device;
  final ValueChanged<StandbyPreferences> onStandbyChanged;
  final ValueChanged<DeviceSettings> onDeviceChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SettingsCard(
          title: 'Bố cục & Hình nền Deck',
          icon: Icons.grid_view_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kích cỡ lưới nút (Home Grid Scale)',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Lớn (4×2)'),
                    selected: device.gridScale == GridScale.large,
                    onSelected: (_) => onDeviceChanged(
                        device.copyWith(gridScale: GridScale.large)),
                  ),
                  ChoiceChip(
                    label: const Text('Vừa (5×3)'),
                    selected: device.gridScale == GridScale.standard,
                    onSelected: (_) => onDeviceChanged(
                        device.copyWith(gridScale: GridScale.standard)),
                  ),
                  ChoiceChip(
                    label: const Text('Nhỏ (6×3)'),
                    selected: device.gridScale == GridScale.dense,
                    onSelected: (_) => onDeviceChanged(
                        device.copyWith(gridScale: GridScale.dense)),
                  ),
                  ChoiceChip(
                    label: const Text('Macro (5×5)'),
                    selected: device.gridScale == GridScale.macro5x5,
                    onSelected: (_) => onDeviceChanged(
                        device.copyWith(gridScale: GridScale.macro5x5)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Nguồn ảnh nền (đồng bộ chung Host Studio & AI)',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Ảnh Bing'),
                    selected:
                        device.deckBackground == DeckBackgroundStyle.bingDaily,
                    onSelected: (_) => onDeviceChanged(device.copyWith(
                        deckBackground: DeckBackgroundStyle.bingDaily)),
                  ),
                  ChoiceChip(
                    label: const Text('Ảnh nền Windows'),
                    selected:
                        device.deckBackground == DeckBackgroundStyle.windowsPc,
                    onSelected: (_) => onDeviceChanged(device.copyWith(
                        deckBackground: DeckBackgroundStyle.windowsPc)),
                  ),
                  ChoiceChip(
                    label: const Text('Ảnh Anime'),
                    selected: device.deckBackground ==
                        DeckBackgroundStyle.animeOnline,
                    onSelected: (_) => onDeviceChanged(device.copyWith(
                        deckBackground: DeckBackgroundStyle.animeOnline)),
                  ),
                  ChoiceChip(
                    label: const Text('Gradient Xanh'),
                    selected: device.deckBackground ==
                        DeckBackgroundStyle.gradientOcean,
                    onSelected: (_) => onDeviceChanged(device.copyWith(
                        deckBackground: DeckBackgroundStyle.gradientOcean)),
                  ),
                  ChoiceChip(
                    label: const Text('Gradient Tím'),
                    selected: device.deckBackground ==
                        DeckBackgroundStyle.gradientSunset,
                    onSelected: (_) => onDeviceChanged(device.copyWith(
                        deckBackground: DeckBackgroundStyle.gradientSunset)),
                  ),
                  ChoiceChip(
                    label: const Text('Tối phẳng'),
                    selected:
                        device.deckBackground == DeckBackgroundStyle.solidDark,
                    onSelected: (_) => onDeviceChanged(device.copyWith(
                        deckBackground: DeckBackgroundStyle.solidDark)),
                  ),
                ],
              ),
              if (device.deckBackground == DeckBackgroundStyle.animeOnline)
                AnimeIntervalSelector(
                  interval: device.animeInterval,
                  onChanged: (v) =>
                      onDeviceChanged(device.copyWith(animeInterval: v)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        NotionThemePickerCard(
          selectedId: device.themeOverrideId,
          onSelected: (id) =>
              onDeviceChanged(device.copyWith(themeOverrideId: id)),
        ),
        const SizedBox(height: 10),
        _SettingsCard(
          title: 'Thu gọn Full Deck & Cụm nút Deck',
          icon: Icons.sensors_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IdleClusterPreviewControl(
                scale: device.idleClusterScale,
                onChanged: (v) =>
                    onDeviceChanged(device.copyWith(idleClusterScale: v)),
              ),
              const SizedBox(height: 12),
              const Text(
                'Tự thu gọn Full Deck về Deck',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: const [
                  (0, 'Tắt'),
                  (10, '10s'),
                  (20, '20s'),
                  (30, '30s'),
                  (60, '1p'),
                  (120, '2p'),
                  (300, '5p'),
                ].map((opt) {
                  return ChoiceChip(
                    label: Text(opt.$2),
                    selected: device.autoCollapseSeconds == opt.$1,
                    onSelected: (_) => onDeviceChanged(
                        device.copyWith(autoCollapseSeconds: opt.$1)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Vẫy tay gần màn hình để mở Deck'),
                subtitle: const Text(
                  'Dùng cảm biến tiệm cận (IR), không dùng camera',
                  style: TextStyle(fontSize: 11.5),
                ),
                value: device.proximityWakeEnabled,
                onChanged: (v) =>
                    onDeviceChanged(device.copyWith(proximityWakeEnabled: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ClockSettingsPanel extends StatelessWidget {
  const ClockSettingsPanel({
    super.key,
    required this.standby,
    required this.onStandbyChanged,
    this.onCycleBackdrop,
  });

  final StandbyPreferences standby;
  final ValueChanged<StandbyPreferences> onStandbyChanged;
  final VoidCallback? onCycleBackdrop;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SettingsCard(
          title: 'Hiển thị Đồng hồ',
          icon: Icons.schedule_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kiểu đồng hồ',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Hiện đại'),
                    selected: standby.clockStyle == ClockStyle.modern,
                    onSelected: (_) => onStandbyChanged(
                        standby.copyWith(clockStyle: ClockStyle.modern)),
                  ),
                  ChoiceChip(
                    label: const Text('Retro Flip'),
                    selected: standby.clockStyle == ClockStyle.retro,
                    onSelected: (_) => onStandbyChanged(
                        standby.copyWith(clockStyle: ClockStyle.retro)),
                  ),
                  ChoiceChip(
                    label: const Text('Ấm áp'),
                    selected: standby.clockStyle == ClockStyle.cozy,
                    onSelected: (_) => onStandbyChanged(
                        standby.copyWith(clockStyle: ClockStyle.cozy)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Hiệu ứng nền (20fps nhẹ CPU)',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Đom đóm'),
                    selected: standby.ambientEffect == AmbientEffect.fireflies,
                    onSelected: (_) => onStandbyChanged(standby.copyWith(
                        ambientEffect: AmbientEffect.fireflies)),
                  ),
                  ChoiceChip(
                    label: const Text('Mưa nhẹ'),
                    selected: standby.ambientEffect == AmbientEffect.rain,
                    onSelected: (_) => onStandbyChanged(
                        standby.copyWith(ambientEffect: AmbientEffect.rain)),
                  ),
                  ChoiceChip(
                    label: const Text('Sao trời'),
                    selected: standby.ambientEffect == AmbientEffect.stars,
                    onSelected: (_) => onStandbyChanged(
                        standby.copyWith(ambientEffect: AmbientEffect.stars)),
                  ),
                  ChoiceChip(
                    label: const Text('Tắt'),
                    selected: standby.ambientEffect == AmbientEffect.none,
                    onSelected: (_) => onStandbyChanged(
                        standby.copyWith(ambientEffect: AmbientEffect.none)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SyncSettingsPanel extends StatelessWidget {
  const SyncSettingsPanel({
    super.key,
    required this.isHostConnected,
    required this.onRefreshWeatherAndPhotos,
    this.onRefreshDeck,
    this.idleTheme,
    this.onRefreshIdleTheme,
  });

  final bool isHostConnected;
  final VoidCallback onRefreshWeatherAndPhotos;
  final VoidCallback? onRefreshDeck;
  final IdleThemeSpec? idleTheme;
  final Future<void> Function()? onRefreshIdleTheme;

  @override
  Widget build(BuildContext context) {
    final spec = idleTheme ?? const IdleThemeSpec();
    final sourceBadge =
        spec.source == 'gemini' ? 'Gemini AI' : 'Local Analyzer';

    return Column(
      children: [
        if (isHostConnected && onRefreshIdleTheme != null) ...[
          _SettingsCard(
            title: 'AI Phối màu & Bố cục (NotionThemes)',
            icon: Icons.auto_awesome_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Đang dùng: ${spec.themeName} ($sourceBadge) • Nền: ${spec.wallpaperSource}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(context);
                    await onRefreshIdleTheme!();
                  },
                  icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                  label: const Text('Phối lại giao diện theo ảnh nền'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (isHostConnected && onRefreshDeck != null) ...[
          _SettingsCard(
            title: 'Đồng bộ Host PC',
            icon: Icons.sync_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tải lại danh sách nút bấm và mức âm lượng mới nhất từ máy tính.',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    onRefreshDeck!();
                  },
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: const Text('Đồng bộ lại nút & âm lượng'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        _SettingsCard(
          title: 'Dữ liệu mạng (Thời tiết & Ảnh Bing)',
          icon: Icons.cloud_sync_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Làm mới ảnh nền Bing hôm nay, dự báo thời tiết và câu quote.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  onRefreshWeatherAndPhotos();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Cập nhật Thời tiết & Ảnh Bing'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
