import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

class EditorSliderSourceTab extends StatelessWidget {
  const EditorSliderSourceTab({
    super.key,
    required this.mixer,
    required this.currentItem,
    required this.onUpdate,
  });

  final MixerState mixer;
  final DeckButton currentItem;
  final ValueChanged<DeckButton> onUpdate;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        _choiceCard(
          title: 'Âm lượng tổng Windows',
          subtitle: 'Master Volume + nút Mute',
          icon: Icons.volume_up_rounded,
          selected: currentItem.sliderKind == 'master_volume',
          onTap: () => onUpdate(currentItem.copyWith(
            label: 'Âm lượng PC',
            sliderKind: 'master_volume',
            target: '',
          )),
        ),
        const SizedBox(height: 8),
        if (mixer.monitors.isEmpty)
          _choiceCard(
            title: 'Độ sáng màn hình PC #1',
            subtitle: 'WMI / DDC-CI',
            icon: Icons.brightness_6_rounded,
            selected: currentItem.sliderKind == 'monitor_brightness',
            onTap: () => onUpdate(currentItem.copyWith(
              label: 'Độ sáng PC',
              sliderKind: 'monitor_brightness',
              monitorIndex: 0,
              target: '',
            )),
          )
        else
          ...mixer.monitors.map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _choiceCard(
                title: 'Độ sáng: ${m.name}',
                subtitle: 'Hiện tại ${m.brightness}%',
                icon: Icons.brightness_6_rounded,
                selected: currentItem.sliderKind == 'monitor_brightness' &&
                    currentItem.monitorIndex == m.id,
                onTap: () => onUpdate(currentItem.copyWith(
                  label: m.name,
                  sliderKind: 'monitor_brightness',
                  monitorIndex: m.id,
                  target: '',
                )),
              ),
            ),
          ),
        ...mixer.audioSessions.map(
          (s) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _choiceCard(
              title: 'App Mixer: ${s.name}',
              subtitle: 'Âm lượng hiện tại ${s.volume}%',
              icon: Icons.tune_rounded,
              selected: currentItem.sliderKind == 'app_volume' &&
                  (currentItem.target ?? '') == s.id,
              onTap: () => onUpdate(currentItem.copyWith(
                label: s.name,
                sliderKind: 'app_volume',
                target: s.id,
              )),
            ),
          ),
        ),
      ],
    );
  }

  Widget _choiceCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color:
              selected ? AppColors.accentBlue.withAlpha(32) : AppColors.bgSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.accentBlue : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon,
                size: 20,
                color: selected ? AppColors.accentBlue : AppColors.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EditorSliderSizeTab extends StatelessWidget {
  const EditorSliderSizeTab({
    super.key,
    required this.currentItem,
    required this.maxCols,
    required this.maxRows,
    required this.onUpdate,
  });

  final DeckButton currentItem;
  final int maxCols;
  final int maxRows;
  final ValueChanged<DeckButton> onUpdate;

  @override
  Widget build(BuildContext context) {
    final options = <(String, int, int, bool)>[
      ('Thanh ngang 2×1', 2, 1, maxCols >= 2),
      ('Thanh ngang 3×1', 3, 1, maxCols >= 3),
      ('Thanh dọc 1×2', 1, 2, maxRows >= 2),
      ('Thanh dọc 1×3', 1, 3, maxRows >= 3),
    ];

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: 86,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
      ),
      itemCount: options.length,
      itemBuilder: (_, i) {
        final (label, cSpan, rSpan, enabled) = options[i];
        final selected =
            currentItem.colSpan == cSpan && currentItem.rowSpan == rSpan;
        final accent = parseHexColor(currentItem.colorHex);
        return InkWell(
          onTap: enabled
              ? () => onUpdate(
                  currentItem.copyWith(colSpan: cSpan, rowSpan: rSpan))
              : null,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: selected ? accent.withAlpha(32) : AppColors.bgSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? accent : AppColors.border,
                width: selected ? 1.8 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  rSpan > 1 ? Icons.swap_vert_rounded : Icons.swap_horiz_rounded,
                  color: enabled
                      ? (selected ? accent : AppColors.textPrimary)
                      : AppColors.textSecondary,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: enabled
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
