import 'package:flutter/services.dart';

class DeviceChannel {
  static const MethodChannel _device = MethodChannel('deskdeck/device');
  static const EventChannel _proximity = EventChannel('deskdeck/proximity');
  static const EventChannel _brightness = EventChannel('deskdeck/brightness');

  static Stream<bool>? _proximityStream;
  static Stream<({double brightness, bool isAuto})>? _brightnessStream;

  static Future<void> setWakelock(bool enabled) async {
    try {
      await _device.invokeMethod<void>('setWakelock', {'enabled': enabled});
    } catch (_) {}
  }

  /// Sets window screen brightness (`-1.0` = system auto, `0.02..1.0` = override).
  static Future<void> setBrightness(double value) async {
    try {
      await _device.invokeMethod<void>('setBrightness', {'value': value});
    } catch (_) {}
  }

  /// Reads current Android system brightness (`0.05..1.0`) and system auto mode.
  static Future<({double brightness, bool isAuto})?> getSystemBrightness() async {
    try {
      final res = await _device.invokeMapMethod<String, dynamic>(
        'getSystemBrightness',
      );
      if (res == null) return null;
      final raw = res['brightness'];
      if (raw is! num) return null;
      return (
        brightness: raw.toDouble().clamp(0.05, 1.0),
        isAuto: res['autoMode'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<bool> hasProximitySensor() async {
    try {
      final res = await _device.invokeMethod<bool>('hasProximitySensor');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String> getDeviceName() async {
    try {
      final res = await _device.invokeMethod<String>('getDeviceName');
      if (res != null && res.trim().isNotEmpty) return res.trim();
    } catch (_) {}
    return 'DeskDeck Android';
  }

  static Stream<bool> get proximityStream {
    _proximityStream ??= _proximity
        .receiveBroadcastStream()
        .map((event) => event == true)
        .handleError((_) {});
    return _proximityStream!;
  }

  static Stream<({double brightness, bool isAuto})> get brightnessStream {
    _brightnessStream ??= _brightness
        .receiveBroadcastStream()
        .where((event) => event is Map && event['brightness'] is num)
        .map((event) {
          final map = event as Map;
          return (
            brightness: (map['brightness'] as num).toDouble().clamp(0.05, 1.0),
            isAuto: map['autoMode'] == true,
          );
        })
        .handleError((_) {});
    return _brightnessStream!;
  }
}
