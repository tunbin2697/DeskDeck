import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';

Future<void> showStandbySettingsSheet({
  required BuildContext context,
  required StandbyPreferences current,
  required ValueChanged<StandbyPreferences> onChanged,
  required VoidCallback onRefreshAll,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.bgSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: AppColors.border),
    ),
    builder: (ctx) {
      var draft = current;
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          void update(StandbyPreferences next) {
            setModalState(() => draft = next);
            onChanged(next);
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Tùy chỉnh Đồng hồ & Trang trí',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onRefreshAll();
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Cập nhật mạng'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Kiểu đồng hồ',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Hiện đại'),
                        selected: draft.clockStyle == ClockStyle.modern,
                        onSelected: (_) =>
                            update(draft.copyWith(clockStyle: ClockStyle.modern)),
                      ),
                      ChoiceChip(
                        label: const Text('Retro Flip'),
                        selected: draft.clockStyle == ClockStyle.retro,
                        onSelected: (_) =>
                            update(draft.copyWith(clockStyle: ClockStyle.retro)),
                      ),
                      ChoiceChip(
                        label: const Text('Ấm áp'),
                        selected: draft.clockStyle == ClockStyle.cozy,
                        onSelected: (_) =>
                            update(draft.copyWith(clockStyle: ClockStyle.cozy)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Hiệu ứng nền (nhẹ CPU)',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Đom đóm'),
                        selected: draft.ambientEffect == AmbientEffect.fireflies,
                        onSelected: (_) => update(
                            draft.copyWith(ambientEffect: AmbientEffect.fireflies)),
                      ),
                      ChoiceChip(
                        label: const Text('Mưa nhẹ'),
                        selected: draft.ambientEffect == AmbientEffect.rain,
                        onSelected: (_) => update(
                            draft.copyWith(ambientEffect: AmbientEffect.rain)),
                      ),
                      ChoiceChip(
                        label: const Text('Sao trời'),
                        selected: draft.ambientEffect == AmbientEffect.stars,
                        onSelected: (_) => update(
                            draft.copyWith(ambientEffect: AmbientEffect.stars)),
                      ),
                      ChoiceChip(
                        label: const Text('Tắt'),
                        selected: draft.ambientEffect == AmbientEffect.none,
                        onSelected: (_) => update(
                            draft.copyWith(ambientEffect: AmbientEffect.none)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ảnh đẹp mỗi ngày (Bing)'),
                    subtitle: const Text(
                      'Tự tải ảnh mới mỗi ngày, tối ưu 720px cho Realme C12',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: draft.useDailyPhoto,
                    onChanged: (v) => update(draft.copyWith(useDailyPhoto: v)),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Thành phố thời tiết',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: List.generate(kCityPresets.length, (i) {
                      return ChoiceChip(
                        label: Text(kCityPresets[i].name),
                        selected: draft.cityIndex == i,
                        onSelected: (_) => update(draft.copyWith(cityIndex: i)),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tự chuyển sang Đồng hồ khi rảnh trên Deck',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [0, 2, 5].map((mins) {
                      return ChoiceChip(
                        label: Text(mins == 0 ? 'Tắt' : '$mins phút'),
                        selected: draft.autoIdleMinutes == mins,
                        onSelected: (_) =>
                            update(draft.copyWith(autoIdleMinutes: mins)),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
