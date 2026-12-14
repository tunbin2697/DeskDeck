import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/platform/device_channel.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

Future<void> showDeviceSettingsSheet({
  required BuildContext context,
  required DeviceSettings current,
  required ValueChanged<DeviceSettings> onChanged,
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
          void update(DeviceSettings next) {
            setModalState(() => draft = next);
            onChanged(next);
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Cảm biến & Độ sáng màn hình',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Vẫy tay gần màn hình để mở Deck'),
                    subtitle: const Text(
                      'Dùng cảm biến tiệm cận (IR), không bật camera nên không tốn pin',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: draft.proximityWakeEnabled,
                    onChanged: (v) =>
                        update(draft.copyWith(proximityWakeEnabled: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tự điều chỉnh độ sáng màn hình'),
                    subtitle: const Text(
                      'Tự giảm độ sáng khi ở trang Đồng hồ, tăng lại khi dùng Deck',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: draft.autoBrightnessEnabled,
                    onChanged: (v) {
                      update(draft.copyWith(autoBrightnessEnabled: v));
                      if (!v) {
                        DeviceChannel.setBrightness(-1.0);
                      } else {
                        DeviceChannel.setBrightness(draft.activeBrightness);
                      }
                    },
                  ),
                  if (draft.autoBrightnessEnabled) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Độ sáng khi Idle (Đồng hồ): ${(draft.idleBrightness * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Slider(
                      value: draft.idleBrightness,
                      min: 0.05,
                      max: 1.0,
                      onChanged: (v) {
                        update(draft.copyWith(idleBrightness: v));
                        DeviceChannel.setBrightness(v);
                      },
                    ),
                    Text(
                      'Độ sáng khi điều khiển Deck: ${(draft.activeBrightness * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Slider(
                      value: draft.activeBrightness,
                      min: 0.1,
                      max: 1.0,
                      onChanged: (v) {
                        update(draft.copyWith(activeBrightness: v));
                        DeviceChannel.setBrightness(v);
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
