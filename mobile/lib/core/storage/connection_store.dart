import 'package:shared_preferences/shared_preferences.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';

class ConnectionStore {
  static const _kIp = 'deskdeck_ip';
  static const _kPort = 'deskdeck_port';
  static const _kToken = 'deskdeck_token';
  static const _kHostName = 'deskdeck_host_name';
  static const _kClientId = 'deskdeck_client_id';

  static const _kProxWake = 'deskdeck_prox_wake';
  static const _kAutoBright = 'deskdeck_auto_bright';
  static const _kManualBright = 'deskdeck_manual_bright';
  static const _kScreenTimeout = 'deskdeck_screen_timeout';
  static const _kIdleBright = 'deskdeck_idle_bright';
  static const _kActiveBright = 'deskdeck_active_bright';
  static const _kGridScale = 'deskdeck_grid_scale';
  static const _kDeckBg = 'deskdeck_deck_bg';
  static const _kIdleClusterScale = 'deskdeck_idle_cluster_scale';
  static const _kAutoCollapseSec = 'deskdeck_auto_collapse_sec';
  static const _kAnimeInterval = 'deskdeck_anime_interval';
  static const _kThemeOverrideId = 'deskdeck_theme_override_id';

  Future<HostCredentials?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString(_kIp);
    final port = prefs.getInt(_kPort);
    final token = prefs.getString(_kToken);
    final hostName = prefs.getString(_kHostName);

    if (ip == null || ip.isEmpty || port == null || token == null || token.isEmpty) {
      return null;
    }
    return HostCredentials(
      ip: ip,
      port: port,
      token: token,
      hostName: hostName ?? 'Windows PC',
    );
  }

  Future<void> save(HostCredentials creds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kIp, creds.ip);
    await prefs.setInt(_kPort, creds.port);
    await prefs.setString(_kToken, creds.token);
    await prefs.setString(_kHostName, creds.hostName);
  }

  Future<String> getOrCreateClientId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_kClientId);
    if (existing != null && existing.isNotEmpty) return existing;
    final created =
        'mob_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    await prefs.setString(_kClientId, created);
    return created;
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kIp);
    await prefs.remove(_kPort);
    await prefs.remove(_kToken);
    await prefs.remove(_kHostName);
  }

  Future<DeviceSettings> loadDeviceSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final scaleIdx =
        (prefs.getInt(_kGridScale) ?? 1).clamp(0, GridScale.values.length - 1);
    final bgIdx = (prefs.getInt(_kDeckBg) ?? DeckBackgroundStyle.windowsPc.index)
        .clamp(0, DeckBackgroundStyle.values.length - 1);
    final timeoutIdx = (prefs.getInt(_kScreenTimeout) ??
            ScreenTimeoutMode.never.index)
        .clamp(0, ScreenTimeoutMode.values.length - 1);
    final animeIdx = (prefs.getInt(_kAnimeInterval) ??
            AnimeInterval.hour1.index)
        .clamp(0, AnimeInterval.values.length - 1);
    return DeviceSettings(
      proximityWakeEnabled: prefs.getBool(_kProxWake) ?? false,
      autoBrightnessEnabled: prefs.getBool(_kAutoBright) ?? true,
      manualBrightness:
          (prefs.getDouble(_kManualBright) ?? 0.75).clamp(0.05, 1.0),
      screenTimeout: ScreenTimeoutMode.values[timeoutIdx],
      idleBrightness: (prefs.getDouble(_kIdleBright) ?? 0.25).clamp(0.05, 1.0),
      activeBrightness:
          (prefs.getDouble(_kActiveBright) ?? 0.75).clamp(0.1, 1.0),
      gridScale: GridScale.values[scaleIdx],
      deckBackground: DeckBackgroundStyle.values[bgIdx],
      idleClusterScale:
          (prefs.getDouble(_kIdleClusterScale) ?? 0.62).clamp(0.35, 0.85),
      autoCollapseSeconds:
          (prefs.getInt(_kAutoCollapseSec) ?? 30).clamp(0, 600),
      animeInterval: AnimeInterval.values[animeIdx],
      themeOverrideId: prefs.getString(_kThemeOverrideId) ?? 'auto',
    );
  }

  Future<void> saveDeviceSettings(DeviceSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kProxWake, settings.proximityWakeEnabled);
    await prefs.setBool(_kAutoBright, settings.autoBrightnessEnabled);
    await prefs.setDouble(_kManualBright, settings.manualBrightness);
    await prefs.setInt(_kScreenTimeout, settings.screenTimeout.index);
    await prefs.setDouble(_kIdleBright, settings.idleBrightness);
    await prefs.setDouble(_kActiveBright, settings.activeBrightness);
    await prefs.setInt(_kGridScale, settings.gridScale.index);
    await prefs.setInt(_kDeckBg, settings.deckBackground.index);
    await prefs.setDouble(_kIdleClusterScale, settings.idleClusterScale);
    await prefs.setInt(_kAutoCollapseSec, settings.autoCollapseSeconds);
    await prefs.setInt(_kAnimeInterval, settings.animeInterval.index);
    await prefs.setString(_kThemeOverrideId, settings.themeOverrideId);
  }
}
