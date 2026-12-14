enum GridScale { large, standard, dense, macro5x5 }

enum DeckBackgroundStyle {
  bingDaily,
  windowsPc,
  animeOnline,
  gradientOcean,
  gradientSunset,
  solidDark,
}

enum AnimeInterval {
  min30,
  hour1,
  hour5,
  hour10,
  day1;

  int get minutes {
    switch (this) {
      case AnimeInterval.min30:
        return 30;
      case AnimeInterval.hour1:
        return 60;
      case AnimeInterval.hour5:
        return 300;
      case AnimeInterval.hour10:
        return 600;
      case AnimeInterval.day1:
        return 1440;
    }
  }

  String get label {
    switch (this) {
      case AnimeInterval.min30:
        return '30 phút';
      case AnimeInterval.hour1:
        return '1 tiếng';
      case AnimeInterval.hour5:
        return '5 tiếng';
      case AnimeInterval.hour10:
        return '10 tiếng';
      case AnimeInterval.day1:
        return '1 ngày';
    }
  }
}

enum ScreenTimeoutMode {
  min1,
  min2,
  min5,
  min10,
  min15,
  system,
  never;

  int? get timeoutMinutes {
    switch (this) {
      case ScreenTimeoutMode.min1:
        return 1;
      case ScreenTimeoutMode.min2:
        return 2;
      case ScreenTimeoutMode.min5:
        return 5;
      case ScreenTimeoutMode.min10:
        return 10;
      case ScreenTimeoutMode.min15:
        return 15;
      case ScreenTimeoutMode.system:
      case ScreenTimeoutMode.never:
        return null;
    }
  }

  String get shortLabel {
    switch (this) {
      case ScreenTimeoutMode.min1:
        return '1p';
      case ScreenTimeoutMode.min2:
        return '2p';
      case ScreenTimeoutMode.min5:
        return '5p';
      case ScreenTimeoutMode.min10:
        return '10p';
      case ScreenTimeoutMode.min15:
        return '15p';
      case ScreenTimeoutMode.system:
        return 'Sys';
      case ScreenTimeoutMode.never:
        return 'Never';
    }
  }

  String get fullLabel {
    switch (this) {
      case ScreenTimeoutMode.min1:
        return '1 phút';
      case ScreenTimeoutMode.min2:
        return '2 phút';
      case ScreenTimeoutMode.min5:
        return '5 phút';
      case ScreenTimeoutMode.min10:
        return '10 phút';
      case ScreenTimeoutMode.min15:
        return '15 phút';
      case ScreenTimeoutMode.system:
        return 'System';
      case ScreenTimeoutMode.never:
        return 'Never';
    }
  }
}

(int cols, int rows) gridDimensionsForScale(GridScale scale, bool isLandscape) {
  if (isLandscape) {
    switch (scale) {
      case GridScale.large:
        return (4, 2);
      case GridScale.standard:
        return (5, 3);
      case GridScale.dense:
        return (6, 3);
      case GridScale.macro5x5:
        return (5, 5);
    }
  }
  switch (scale) {
    case GridScale.large:
      return (3, 4);
    case GridScale.standard:
      return (3, 5);
    case GridScale.dense:
      return (4, 5);
    case GridScale.macro5x5:
      return (4, 5);
  }
}

class DeviceSettings {
  const DeviceSettings({
    this.proximityWakeEnabled = false,
    this.autoBrightnessEnabled = true,
    this.manualBrightness = 0.75,
    this.screenTimeout = ScreenTimeoutMode.never,
    this.idleBrightness = 0.25,
    this.activeBrightness = 0.75,
    this.gridScale = GridScale.standard,
    this.deckBackground = DeckBackgroundStyle.windowsPc,
    this.idleClusterScale = 0.62,
    this.autoCollapseSeconds = 30,
    this.animeInterval = AnimeInterval.hour1,
    this.themeOverrideId = 'auto',
  });

  final bool proximityWakeEnabled;
  final bool autoBrightnessEnabled;
  final double manualBrightness;
  final ScreenTimeoutMode screenTimeout;
  final double idleBrightness;
  final double activeBrightness;
  final GridScale gridScale;
  final DeckBackgroundStyle deckBackground;
  final double idleClusterScale;
  final int autoCollapseSeconds;
  final AnimeInterval animeInterval;
  final String themeOverrideId;

  DeviceSettings copyWith({
    bool? proximityWakeEnabled,
    bool? autoBrightnessEnabled,
    double? manualBrightness,
    ScreenTimeoutMode? screenTimeout,
    double? idleBrightness,
    double? activeBrightness,
    GridScale? gridScale,
    DeckBackgroundStyle? deckBackground,
    double? idleClusterScale,
    int? autoCollapseSeconds,
    AnimeInterval? animeInterval,
    String? themeOverrideId,
  }) {
    return DeviceSettings(
      proximityWakeEnabled: proximityWakeEnabled ?? this.proximityWakeEnabled,
      autoBrightnessEnabled:
          autoBrightnessEnabled ?? this.autoBrightnessEnabled,
      manualBrightness:
          (manualBrightness ?? this.manualBrightness).clamp(0.05, 1.0),
      screenTimeout: screenTimeout ?? this.screenTimeout,
      idleBrightness: idleBrightness ?? this.idleBrightness,
      activeBrightness: activeBrightness ?? this.activeBrightness,
      gridScale: gridScale ?? this.gridScale,
      deckBackground: deckBackground ?? this.deckBackground,
      idleClusterScale:
          (idleClusterScale ?? this.idleClusterScale).clamp(0.35, 0.85),
      autoCollapseSeconds:
          (autoCollapseSeconds ?? this.autoCollapseSeconds).clamp(0, 600),
      animeInterval: animeInterval ?? this.animeInterval,
      themeOverrideId: themeOverrideId ?? this.themeOverrideId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceSettings &&
          proximityWakeEnabled == other.proximityWakeEnabled &&
          autoBrightnessEnabled == other.autoBrightnessEnabled &&
          manualBrightness == other.manualBrightness &&
          screenTimeout == other.screenTimeout &&
          idleBrightness == other.idleBrightness &&
          activeBrightness == other.activeBrightness &&
          gridScale == other.gridScale &&
          deckBackground == other.deckBackground &&
          idleClusterScale == other.idleClusterScale &&
          autoCollapseSeconds == other.autoCollapseSeconds &&
          animeInterval == other.animeInterval &&
          themeOverrideId == other.themeOverrideId;

  @override
  int get hashCode => Object.hash(
        proximityWakeEnabled,
        autoBrightnessEnabled,
        manualBrightness,
        screenTimeout,
        idleBrightness,
        activeBrightness,
        gridScale,
        deckBackground,
        idleClusterScale,
        autoCollapseSeconds,
        animeInterval,
        themeOverrideId,
      );
}
