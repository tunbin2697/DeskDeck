import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

class AnimeIntervalSelector extends StatelessWidget {
  const AnimeIntervalSelector({
    super.key,
    required this.interval,
    required this.onChanged,
  });

  final AnimeInterval interval;
  final ValueChanged<AnimeInterval> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        const Text(
          'Chu kỳ đổi ảnh Anime (theo khung giờ trong ngày)',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: AnimeInterval.values.map((item) {
            return ChoiceChip(
              label: Text(item.label),
              selected: interval == item,
              onSelected: (_) => onChanged(item),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class NotionThemePickerCard extends StatelessWidget {
  const NotionThemePickerCard({
    super.key,
    required this.selectedId,
    required this.onSelected,
  });

  final String selectedId;
  final ValueChanged<String> onSelected;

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
              const Row(
                children: [
                  Icon(Icons.palette_outlined,
                      size: 17, color: AppColors.accentBlue),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bảng màu NotionTheme',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Đổi màu nền thẻ, đồng hồ & thanh kéo (giữ nguyên màu viền nút macro).',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    avatar: const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: const Text('Tự động (AI)'),
                    selected: selectedId == 'auto',
                    onSelected: (_) => onSelected('auto'),
                  ),
                  ...kNotionThemes.map((palette) {
                    return ChoiceChip(
                      avatar: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: palette.accentColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: palette.surfaceColor,
                            width: 1.5,
                          ),
                        ),
                      ),
                      label: Text(palette.name),
                      selected: selectedId == palette.id,
                      onSelected: (_) => onSelected(palette.id),
                    );
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
