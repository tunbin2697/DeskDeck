import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/theme/app_theme.dart';

/// Visual live preview and slider for adjusting the Idle Deck cluster width ratio.
class IdleClusterPreviewControl extends StatelessWidget {
  const IdleClusterPreviewControl({
    super.key,
    required this.scale,
    required this.onChanged,
  });

  final double scale;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final pct = (scale * 100).round();
    final isMacro = scale <= 0.50;
    final hint = isMacro ? 'Gọn (Macro Keyboard)' : 'Vừa tay (Cảm ứng)';
    final clamped = scale.clamp(0.35, 0.85);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Kích cỡ cụm nút khi Idle',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (isMacro ? AppColors.accentAmber : AppColors.accentBlue)
                    .withAlpha(32),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$pct% • $hint',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isMacro ? AppColors.accentAmber : AppColors.accentBlue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 82,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.bgBase,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final rightW = constraints.maxWidth * clamped;
              final leftW = constraints.maxWidth - rightW;
              return Row(
                children: [
                  SizedBox(
                    width: leftW,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              '12:45',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              'Thứ 5 • Pomodoro 25:00',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary.withAlpha(210),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: rightW,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141923),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: AppColors.accentBlue.withAlpha(140),
                      ),
                    ),
                    child: Column(
                      children: List.generate(3, (r) {
                        return Expanded(
                          child: Row(
                            children: List.generate(5, (c) {
                              final color = (r == 0 && c < 4)
                                  ? AppColors.accentAmber
                                  : (c % 2 == 0
                                      ? AppColors.accentBlue
                                      : AppColors.accentGreen);
                              return Expanded(
                                child: Container(
                                  margin: const EdgeInsets.all(1.5),
                                  decoration: BoxDecoration(
                                    color: color.withAlpha(45),
                                    borderRadius: BorderRadius.circular(3),
                                    border: Border.all(
                                      color: color.withAlpha(180),
                                      width: 0.8,
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            activeTrackColor:
                isMacro ? AppColors.accentAmber : AppColors.accentBlue,
            thumbColor: isMacro ? AppColors.accentAmber : AppColors.accentBlue,
          ),
          child: Slider(
            value: clamped,
            min: 0.35,
            max: 0.85,
            divisions: 10,
            onChanged: onChanged,
          ),
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '35% • Macro Keyboard',
              style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
            ),
            Text(
              '85% • Cảm ứng',
              style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      ],
    );
  }
}
