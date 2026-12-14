import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/deck/deck_screen.dart';
import 'package:deskdeck_mobile/features/deck/widgets/deck_tile.dart';
import 'package:deskdeck_mobile/features/deck/widgets/idle_widget_panel.dart';
import 'package:deskdeck_mobile/features/deck/widgets/slider_widget_tile.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';

void main() {
  test('IdleThemeSpec.fromJson parses AI/local spec and clamps scrim', () {
    final spec = IdleThemeSpec.fromJson({
      'themeId': 'dark_academia',
      'themeName': 'Dark Academia',
      'source': 'gemini',
      'layoutPreset': 'cluster_bottom_left_clock_top_right',
      'scrimOpacity': 1.2,
      'showPomodoro': true,
      'fontStyle': 'serif',
      'bg': '#160D09',
      'surface': '#1F1711',
      'border': '#343129',
      'textPrimary': '#D8DEE9',
      'textSecondary': '#C19A5C',
      'accent': '#EDA033',
    });
    expect(spec.themeId, 'dark_academia');
    expect(spec.scrimOpacity, 0.55);
    expect(spec.layoutPreset.isClusterOnLeft, isTrue);
    expect(spec.layoutPreset.isBottomCorner, isTrue);
    expect(spec.fontStyle, 'serif');

    final overridden = IdleThemeSpec.resolve(spec, 'tokyo_night');
    expect(overridden.themeId, 'tokyo_night');
    expect(overridden.layoutPreset, spec.layoutPreset);
    expect(overridden.source, 'manual');
  });

  testWidgets('DeckScreen compact mode stays compact on button tap, wakes via button, and magnifies sliders', (tester) async {
    final client = DeskClient();
    addTearDown(client.dispose);
    var wakeCount = 0;

    client.deckSnapshot.value = const DeckSnapshot(
      hostName: 'TestPC',
      gridColumns: 5,
      volume: VolumeState(level: 30, muted: false),
      buttons: [
        DeckButton(
          id: 'slider_vol',
          label: 'Âm lượng PC',
          icon: 'volume_up',
          colorHex: '#3B82F6',
          action: 'volume_set',
          kind: 'slider',
          col: 0,
          row: 0,
          colSpan: 2,
          rowSpan: 1,
        ),
        DeckButton(
          id: 'btn_term',
          label: 'Terminal',
          icon: 'terminal',
          colorHex: '#64748B',
          action: 'launch_app',
          col: 2,
          row: 0,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 400,
            child: Row(
              children: [
                Expanded(
                  child: IdleWidgetPanel(
                    clockStyle: ClockStyle.modern,
                    themeSpec: const IdleThemeSpec(),
                    onWakeFullDeck: () => wakeCount++,
                  ),
                ),
                // Exact square-proportion 5x3 container (~360x228)
                SizedBox(
                  width: 360,
                  height: 228,
                  child: DeckScreen(
                    client: client,
                    gridScale: GridScale.standard,
                    deckBackground: DeckBackgroundStyle.solidDark,
                    compact: true,
                    onWakeFullDeck: () => wakeCount++,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Compact mode hides labels while compact Pomodoro pill shows timer
    expect(find.text('Terminal'), findsNothing);
    expect(find.text('Âm lượng PC'), findsNothing);
    expect(find.text('25:00'), findsOneWidget);

    // Verify rendered compact button cell is near-square
    final btnSize = tester.getSize(find.byType(DeckTile));
    expect((btnSize.width - btnSize.height).abs(), lessThan(4.0));

    // Tapping compact button does NOT auto-expand to Full Deck (Deck-Centric)
    await tester.tap(find.byType(DeckTile));
    await tester.pump();
    expect(wakeCount, 0);

    // Tapping explicit "Mở Full Deck" button triggers wake callback
    await tester.tap(find.text('Mở Full Deck'));
    await tester.pump();
    expect(wakeCount, 1);

    // Tapping compact slider opens the Magnifier Loupe overlay showing full label
    await tester.tap(find.byType(SliderWidgetTile));
    await tester.pumpAndSettle();
    expect(find.text('Âm lượng PC'), findsOneWidget);

    // Dismiss magnifier overlay
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Âm lượng PC'), findsNothing);

    // 1-touch press & drag on compact slider updates volume and auto-closes loupe on release
    final startVol = client.volumeState.value.level;
    await tester.drag(find.byType(SliderWidgetTile), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(client.volumeState.value.level, greaterThan(startVol));
    expect(find.text('Âm lượng PC'), findsNothing);
  });

  testWidgets('Monitor brightness slider syncs mixerState and 5x5 Full Deck pages vertically', (tester) async {
    final client = DeskClient();
    addTearDown(client.dispose);
    client.mixerState.value = const MixerState(
      audioSessions: [],
      monitors: [MonitorItem(id: 0, name: 'Primary', brightness: 17)],
    );
    client.deckSnapshot.value = const DeckSnapshot(
      hostName: 'TestPC',
      gridColumns: 5,
      volume: VolumeState(level: 50, muted: false),
      buttons: [
        DeckButton(
          id: 'mon_bright',
          label: 'Độ sáng PC',
          icon: 'brightness',
          colorHex: '#F59E0B',
          action: 'monitor_brightness',
          kind: 'slider',
          sliderKind: 'monitor_brightness',
          col: 0,
          row: 0,
          colSpan: 2,
          rowSpan: 1,
        ),
        DeckButton(
          id: 'row4_btn',
          label: 'Macro Row 5',
          icon: 'code',
          colorHex: '#10B981',
          action: 'launch_app',
          col: 0,
          row: 4,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 400,
            child: DeckScreen(
              client: client,
              gridScale: GridScale.macro5x5,
              deckBackground: DeckBackgroundStyle.solidDark,
              compact: false,
            ),
          ),
        ),
      ),
    );

    // Page 1 shows 1/2, monitor brightness 17%, hides row 4
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('17%'), findsOneWidget);
    expect(find.text('Macro Row 5'), findsNothing);

    // Drag brightness slider right and verify shared mixerState updates off 17%
    await tester.drag(find.byType(SliderWidgetTile), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(client.mixerState.value.monitors.first.brightness, greaterThan(17));

    // Tap Down arrow to switch to Page 2/2 and reveal row 4
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('Macro Row 5'), findsOneWidget);
  });
}
