import 'package:flutter_test/flutter_test.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';

void main() {
  test('DeckSnapshot.fromJson parses host, buttons, and volume', () {
    final snapshot = DeckSnapshot.fromJson({
      'hostName': 'Workstation',
      'gridColumns': 5,
      'volume': {'level': 72, 'muted': false},
      'buttons': [
        {
          'id': 'yt_web',
          'label': 'YouTube',
          'icon': 'sparkles',
          'iconType': 'host_asset',
          'color': '#EF4444',
          'action': 'open_url',
          'target': 'https://youtube.com',
        },
      ],
    });

    expect(snapshot.hostName, 'Workstation');
    expect(snapshot.gridColumns, 5);
    expect(snapshot.volume.level, 72);
    expect(snapshot.volume.muted, isFalse);
    expect(snapshot.buttons.length, 1);
    expect(snapshot.buttons.first.iconType, 'host_asset');
    expect(snapshot.buttons.first.target, 'https://youtube.com');
    expect(snapshot.buttons.first.toJson()['iconType'], 'host_asset');
  });

  test('MixerState, ActionCatalogEntry, PcContext, and DeviceSettings parse cleanly', () {
    final mixer = MixerState.fromJson({
      'audioSessions': [
        {'id': 'chrome.exe', 'name': 'chrome', 'volume': 65, 'muted': false},
      ],
      'monitors': [
        {'id': 0, 'name': 'LG Monitor', 'brightness': 80},
      ],
    });
    expect(mixer.audioSessions.single.volume, 65);
    expect(mixer.monitors.single.brightness, 80);

    final entry = ActionCatalogEntry.fromJson({
      'action': 'open_url',
      'label': 'Mở trang Web',
      'category': 'Web',
      'needsTarget': true,
      'targetHint': 'https://youtube.com',
    });
    expect(entry.needsTarget, isTrue);

    final ctx = PcContext.fromJson({'activeApp': 'Code.exe', 'mode': 'focus'});
    expect(ctx.mode, 'focus');

    const dev = DeviceSettings();
    expect(dev.autoBrightnessEnabled, isTrue);
    expect(dev.manualBrightness, 0.75);
    expect(dev.screenTimeout, ScreenTimeoutMode.never);
    expect(dev.idleClusterScale, 0.62);

    final updated = dev.copyWith(
      autoBrightnessEnabled: false,
      manualBrightness: 0.4,
      screenTimeout: ScreenTimeoutMode.min5,
      gridScale: GridScale.dense,
      idleClusterScale: 0.10,
    );
    expect(updated.idleClusterScale, 0.35);
    expect(dev.copyWith(idleClusterScale: 1.5).idleClusterScale, 0.85);
    expect(updated.autoBrightnessEnabled, isFalse);
    expect(updated.manualBrightness, 0.4);
    expect(updated.screenTimeout, ScreenTimeoutMode.min5);
    expect(updated.screenTimeout.timeoutMinutes, 5);
    expect(updated.screenTimeout.shortLabel, '5p');
    expect(updated.screenTimeout.fullLabel, '5 phút');
    expect(ScreenTimeoutMode.system.timeoutMinutes, isNull);
    expect(ScreenTimeoutMode.never.timeoutMinutes, isNull);
    expect(updated.proximityWakeEnabled, isFalse);
    expect(updated.gridScale, GridScale.dense);
    expect(gridDimensionsForScale(GridScale.large, true), (4, 2));
    expect(gridDimensionsForScale(GridScale.standard, true), (5, 3));
    expect(gridDimensionsForScale(GridScale.standard, false), (3, 5));

    final sliderBtn = DeckButton.fromJson({
      'id': 'slider_bright',
      'label': 'Độ sáng PC',
      'icon': 'speed',
      'color': '#F59E0B',
      'action': 'volume_set',
      'kind': 'slider',
      'sliderKind': 'monitor_brightness',
      'monitorIndex': 1,
      'col': 2,
      'row': 0,
      'colSpan': 2,
    });
    expect(sliderBtn.isSlider, isTrue);
    expect(sliderBtn.colSpan, 2);
    expect(sliderBtn.monitorIndex, 1);
    expect(sliderBtn.toJson()['sliderKind'], 'monitor_brightness');
  });
}
