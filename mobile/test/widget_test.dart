import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/connect/widgets/pin_pad_widget.dart';
import 'package:deskdeck_mobile/features/deck/deck_screen.dart';
import 'package:deskdeck_mobile/features/deck/widgets/deck_tile.dart';
import 'package:deskdeck_mobile/features/deck/widgets/item_editor_sheet.dart';
import 'package:deskdeck_mobile/features/deck/widgets/slider_widget_tile.dart';
import 'package:deskdeck_mobile/features/home/widgets/pull_down_header.dart';
import 'package:deskdeck_mobile/features/home/widgets/unified_settings_sheet.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';

void main() {
  testWidgets('DeckTile renders label and triggers onTap callback', (tester) async {
    var tapped = false;
    const btn = DeckButton(
      id: 'app_notepad',
      label: 'Notepad',
      icon: 'edit_note',
      colorHex: '#6366F1',
      action: 'launch_app',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 140,
            height: 140,
            child: DeckTile(
              button: btn,
              onTap: () => tapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Notepad'), findsOneWidget);
    await tester.tap(find.byType(DeckTile));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('PinPadWidget enters 6 digits, supports backspace, and triggers onCompleted', (tester) async {
    var currentPin = '';
    var completed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Center(
                child: SizedBox(
                  width: 320,
                  child: PinPadWidget(
                    pin: currentPin,
                    enabled: true,
                    onChanged: (next) => setState(() => currentPin = next),
                    onCompleted: () => completed = true,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('2'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pump();
    expect(currentPin, '1');

    for (final d in ['2', '3', '4', '5', '6']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    expect(currentPin, '123456');
    expect(completed, isTrue);
  });

  testWidgets('PullDownHeader supports auto brightness toggle, brightness slider, and 7 screen timeout options', (tester) async {
    var settings = const DeviceSettings(
      autoBrightnessEnabled: true,
      manualBrightness: 0.5,
      screenTimeout: ScreenTimeoutMode.never,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: StatefulBuilder(
          builder: (ctx, setParentState) {
            return Scaffold(
              body: SizedBox(
                width: 800,
                height: 400,
                child: PullDownHeader(
                  isOpen: true,
                  onToggle: (_) {},
                  isHostConnected: true,
                  hostName: 'TestPC',
                  deviceSettings: settings,
                  onDeviceSettingsChanged: (next) {
                    setParentState(() => settings = next);
                  },
                  onOpenSettings: () {},
                  onDisconnect: () {},
                ),
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Never'), findsOneWidget);
    // Sync button must be removed from top quick bar
    expect(find.byIcon(Icons.sync_rounded), findsNothing);

    // Toggle Auto Brightness OFF -> percentage appears
    await tester.tap(find.byIcon(Icons.brightness_auto_rounded));
    await tester.pumpAndSettle();
    expect(settings.autoBrightnessEnabled, isFalse);
    expect(find.text('50%'), findsOneWidget);

    // Toggle Auto Brightness back ON, then drag Slider -> turns Auto OFF
    await tester.tap(find.byIcon(Icons.brightness_6_rounded));
    await tester.pumpAndSettle();
    expect(settings.autoBrightnessEnabled, isTrue);

    await tester.drag(find.byType(Slider), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(settings.autoBrightnessEnabled, isFalse);

    // Tap Screen Timeout pill -> 7 options appear, select 5 phút
    await tester.tap(find.text('Never'));
    await tester.pumpAndSettle();
    for (final mode in ScreenTimeoutMode.values) {
      expect(find.text(mode.fullLabel), findsAtLeastNWidgets(1));
    }
    await tester.tap(find.text('5 phút'));
    await tester.pumpAndSettle();
    expect(settings.screenTimeout, ScreenTimeoutMode.min5);
    expect(find.text('5p'), findsOneWidget);
  });

  testWidgets('Fullscreen 2-column Settings removes Device/Connect tab and houses Sync button', (tester) async {
    var refreshCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  showUnifiedSettingsSheet(
                    context: ctx,
                    initialStandby: const StandbyPreferences(),
                    initialDevice: const DeviceSettings(),
                    isHostConnected: true,
                    hasSavedHost: true,
                    onStandbyChanged: (_) {},
                    onDeviceChanged: (_) {},
                    onRefreshWeatherAndPhotos: () {},
                    onRefreshDeck: () => refreshCount++,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Thiết bị & Kết nối'), findsNothing);
    expect(find.text('Giao diện Deck'), findsOneWidget);
    expect(find.text('Đồng hồ & Hiệu ứng'), findsOneWidget);
    expect(find.text('Đồng bộ dữ liệu'), findsOneWidget);

    await tester.tap(find.text('Đồng bộ dữ liệu'));
    await tester.pumpAndSettle();
    expect(find.text('Đồng bộ lại nút & âm lượng'), findsOneWidget);

    await tester.tap(find.text('Đồng bộ lại nút & âm lượng'));
    await tester.pumpAndSettle();
    expect(refreshCount, 1);
  });

  testWidgets('DeckScreen long-press enters Edit Mode cleanly without Stack Overflow', (tester) async {
    final client = DeskClient();
    addTearDown(client.dispose);
    client.deckSnapshot.value = const DeckSnapshot(
      hostName: 'TestPC',
      gridColumns: 5,
      volume: VolumeState(level: 50, muted: false),
      buttons: [
        DeckButton(
          id: 'app_calc',
          label: 'Calc',
          icon: 'calculate',
          colorHex: '#EC4899',
          action: 'launch_app',
          col: 0,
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
            child: DeckScreen(
              client: client,
              gridScale: GridScale.standard,
              deckBackground: DeckBackgroundStyle.solidDark,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Calc'), findsOneWidget);
    await tester.longPress(find.text('Calc'));
    await tester.pumpAndSettle();

    expect(find.text('Xong'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsWidgets);
  });

  testWidgets('DeckScreen Edit Mode live-drags tiles and animates reflow before finger lifts', (tester) async {
    final client = DeskClient();
    addTearDown(client.dispose);
    client.deckSnapshot.value = const DeckSnapshot(
      hostName: 'TestPC',
      gridColumns: 5,
      volume: VolumeState(level: 50, muted: false),
      buttons: [
        DeckButton(
          id: 'slider_vol',
          label: 'Âm lượng',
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
          id: 'btn_a',
          label: 'TileA',
          icon: 'calculate',
          colorHex: '#EC4899',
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
            child: DeckScreen(
              client: client,
              gridScale: GridScale.standard,
              deckBackground: DeckBackgroundStyle.solidDark,
            ),
          ),
        ),
      ),
    );

    await tester.longPress(find.text('TileA'));
    await tester.pumpAndSettle();

    final tileABefore = tester.getTopLeft(find.text('TileA'));
    final sliderCenter = tester.getCenter(find.byType(SliderWidgetTile));

    // Start dragging slider right by ~160px (1 column step) in incremental moves WITHOUT releasing
    final gesture = await tester.startGesture(sliderCenter);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(130, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    final tileADuringDrag = tester.getTopLeft(find.text('TileA'));
    expect(tileADuringDrag.dx, lessThan(tileABefore.dx));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('Master-Detail ItemEditor updates label automatically when selecting an action', (tester) async {
    final client = DeskClient();
    addTearDown(client.dispose);
    ItemEditResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showItemEditorSheet(
                    context: ctx,
                    client: client,
                    col: 0,
                    row: 0,
                    maxCols: 5,
                    maxRows: 3,
                  );
                },
                child: const Text('Edit'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('1. Action'), findsOneWidget);
    expect(find.text('2. Icon'), findsOneWidget);
    expect(find.text('3. Màu sắc'), findsOneWidget);

    await tester.tap(find.text('Terminal'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(result?.item?.label, 'Terminal');
    expect(result?.item?.action, 'launch_app');
  });

  testWidgets('SliderWidgetTile uses relative drag and never jumps on tap', (tester) async {
    final client = DeskClient();
    addTearDown(client.dispose);
    client.volumeState.value = const VolumeState(level: 20, muted: false);

    const slider = DeckButton(
      id: 'slider_vol',
      label: 'Âm lượng',
      icon: 'volume_up',
      colorHex: '#3B82F6',
      action: 'volume_set',
      kind: 'slider',
      sliderKind: 'master_volume',
      colSpan: 2,
      rowSpan: 1,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              height: 80,
              child: SliderWidgetTile(item: slider, client: client),
            ),
          ),
        ),
      ),
    );

    expect(find.text('20%'), findsOneWidget);

    // Tapping near the right edge (80% width) must NOT jump volume from 20% to 80%
    final box = tester.getRect(find.byType(SliderWidgetTile));
    await tester.tapAt(Offset(box.left + 160, box.center.dy));
    await tester.pump();
    expect(client.volumeState.value.level, 20);

    // Dragging right by +60px on a 200px wide slider (+30%) adjusts smoothly from 20% -> ~50%
    await tester.dragFrom(
      Offset(box.left + 100, box.center.dy),
      const Offset(60, 0),
    );
    await tester.pump();
    expect(client.volumeState.value.level, greaterThan(35));
    expect(client.volumeState.value.level, lessThan(65));
  });
}
