import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/idle_theme_spec.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';
import 'package:deskdeck_mobile/features/standby/widgets/standby_widgets.dart';

/// Focused Idle panel displaying Clock, Date/Weekday, and compact Pomodoro
/// pill styled from [themeSpec], adapting cleanly to left/right/top placement.
class IdleWidgetPanel extends StatelessWidget {
  const IdleWidgetPanel({
    super.key,
    required this.clockStyle,
    required this.onWakeFullDeck,
    this.themeSpec = const IdleThemeSpec(),
    this.alignRight = false,
    this.alignTop = false,
  });

  final ClockStyle clockStyle;
  final VoidCallback onWakeFullDeck;
  final IdleThemeSpec themeSpec;
  final bool alignRight;
  final bool alignTop;

  @override
  Widget build(BuildContext context) {
    final crossAlign =
        alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final boxAlign = alignRight
        ? (alignTop ? Alignment.topRight : Alignment.centerRight)
        : (alignTop ? Alignment.topLeft : Alignment.centerLeft);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onWakeFullDeck,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          alignRight ? 8 : 16,
          alignTop ? 24 : 18,
          alignRight ? 16 : 8,
          14,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Align(
              alignment: boxAlign,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: boxAlign,
                child: Column(
                  crossAxisAlignment: crossAlign,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DeskClockWidget(
                      style: clockStyle,
                      compact: constraints.maxWidth < 260,
                      textColor: themeSpec.textPrimaryColor,
                      accentColor: themeSpec.accentColor,
                      surfaceColor: themeSpec.surfaceColor,
                      borderColor: themeSpec.borderColor,
                      fontStyle: themeSpec.fontStyle,
                    ),
                    if (themeSpec.showPomodoro) ...[
                      const SizedBox(height: 10),
                      PomodoroMiniCard(
                        surfaceColor: themeSpec.surfaceColor,
                        borderColor: themeSpec.borderColor,
                        accentColor: themeSpec.accentColor,
                        textColor: themeSpec.textPrimaryColor,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Material(
                      color: themeSpec.surfaceColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: themeSpec.borderColor),
                      ),
                      child: InkWell(
                        onTap: onWakeFullDeck,
                        borderRadius: BorderRadius.circular(18),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.open_in_full_rounded,
                                  size: 13, color: themeSpec.accentColor),
                              const SizedBox(width: 6),
                              Text(
                                'Mở Full Deck',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: themeSpec.textPrimaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
