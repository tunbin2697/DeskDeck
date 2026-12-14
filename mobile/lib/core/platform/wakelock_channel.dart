import 'package:flutter/services.dart';

class WakelockChannel {
  static const MethodChannel _channel = MethodChannel('deskdeck/wakelock');

  static Future<void> setEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setEnabled', {'enabled': enabled});
    } catch (_) {
      // Safe no-op on platforms/tests without Android host channel
    }
  }
}
