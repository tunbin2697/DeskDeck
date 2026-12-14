import 'dart:async';

import 'package:deskdeck_mobile/core/models/device_settings.dart';
import 'package:deskdeck_mobile/core/platform/device_channel.dart';

/// Centralizes screen brightness and wakelock timeout across all app screens.
class ScreenPowerController {
  Timer? _wakelockTimer;

  void apply(DeviceSettings settings) {
    DeviceChannel.setBrightness(
      settings.autoBrightnessEnabled
          ? -1.0
          : settings.manualBrightness.clamp(0.05, 1.0),
    );
    _applyWakelockTimeout(settings.screenTimeout);
  }

  void onUserInteraction(DeviceSettings settings) {
    if (settings.screenTimeout.timeoutMinutes != null) {
      _applyWakelockTimeout(settings.screenTimeout);
    }
  }

  void _applyWakelockTimeout(ScreenTimeoutMode mode) {
    _wakelockTimer?.cancel();
    _wakelockTimer = null;

    switch (mode) {
      case ScreenTimeoutMode.never:
        DeviceChannel.setWakelock(true);
        break;
      case ScreenTimeoutMode.system:
        DeviceChannel.setWakelock(false);
        break;
      case ScreenTimeoutMode.min1:
      case ScreenTimeoutMode.min2:
      case ScreenTimeoutMode.min5:
      case ScreenTimeoutMode.min10:
      case ScreenTimeoutMode.min15:
        final mins = mode.timeoutMinutes!;
        DeviceChannel.setWakelock(true);
        _wakelockTimer = Timer(Duration(minutes: mins), () {
          DeviceChannel.setWakelock(false);
        });
        break;
    }
  }

  void dispose() {
    _wakelockTimer?.cancel();
    _wakelockTimer = null;
  }
}
