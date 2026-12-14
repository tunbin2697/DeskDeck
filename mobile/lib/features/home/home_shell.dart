import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/platform/device_channel.dart';
import 'package:deskdeck_mobile/features/deck/deck_screen.dart';
import 'package:deskdeck_mobile/features/deck/widgets/deck_background.dart';
import 'package:deskdeck_mobile/features/deck/widgets/idle_widget_panel.dart';
import 'package:deskdeck_mobile/features/home/widgets/pull_down_header.dart';
import 'package:deskdeck_mobile/features/home/widgets/unified_settings_sheet.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';
import 'package:deskdeck_mobile/features/standby/services/standby_service.dart';
import 'package:deskdeck_mobile/features/standby/widgets/ambient_canvas.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.client,
    required this.standbyService,
    required this.deviceSettings,
    required this.onDeviceSettingsChanged,
    required this.onDisconnect,
  });

  final DeskClient client;
  final StandbyService standbyService;
  final DeviceSettings deviceSettings;
  final ValueChanged<DeviceSettings> onDeviceSettingsChanged;
  final Future<void> Function() onDisconnect;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _headerOpen = false;
  bool _deckEditMode = false;
  bool _isFullDeck = false;
  StandbyPreferences _prefs = const StandbyPreferences();
  String? _bingImageUrl;
  String? _animeImageUrl;
  Timer? _collapseTimer;
  StreamSubscription<bool>? _proximitySub;

  @override
  void initState() {
    super.initState();
    widget.client.fetchMixer();
    widget.client.fetchIdleTheme();
    _loadPrefsAndBackdrop();
    _loadAnimeWallpaper();
    _proximitySub = DeviceChannel.proximityStream.listen((isNear) {
      if (!mounted || !isNear) return;
      if (!_isFullDeck && widget.deviceSettings.proximityWakeEnabled) {
        _openFullDeck();
      }
    });
  }

  @override
  void didUpdateWidget(covariant HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deviceSettings.autoCollapseSeconds !=
        widget.deviceSettings.autoCollapseSeconds) {
      _resetCollapseTimer();
    }
    if (oldWidget.deviceSettings.animeInterval !=
            widget.deviceSettings.animeInterval ||
        oldWidget.deviceSettings.deckBackground !=
            widget.deviceSettings.deckBackground) {
      _syncWallpaperSourceToHost();
      if (widget.deviceSettings.deckBackground ==
          DeckBackgroundStyle.animeOnline) {
        _loadAnimeWallpaper();
      }
    }
  }

  Future<void> _syncWallpaperSourceToHost() async {
    final bg = widget.deviceSettings.deckBackground;
    final hostSource = switch (bg) {
      DeckBackgroundStyle.windowsPc => 'windows_pc',
      DeckBackgroundStyle.bingDaily => 'bing_daily',
      DeckBackgroundStyle.animeOnline => 'anime_online',
      _ => null,
    };
    if (hostSource == null) return;
    await widget.client.setWallpaperSource(
      source: hostSource,
      animeIntervalMinutes: widget.deviceSettings.animeInterval.minutes,
    );
  }

  @override
  void dispose() {
    _collapseTimer?.cancel();
    _proximitySub?.cancel();
    super.dispose();
  }

  Future<void> _loadAnimeWallpaper({bool force = false}) async {
    final url = await widget.standbyService.fetchAnimeWallpaperUrl(
      widget.deviceSettings.animeInterval,
      force: force,
    );
    if (mounted && url != null) {
      setState(() => _animeImageUrl = url);
    }
  }

  Future<void> _loadPrefsAndBackdrop() async {
    final prefs = await widget.standbyService.loadPreferences();
    final cached = await widget.standbyService.loadCachedBackdrops();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      if (cached.isNotEmpty) {
        _bingImageUrl = cached[prefs.backdropIndex % cached.length].imageUrl;
      }
    });
    _resetCollapseTimer();

    final fresh = await widget.standbyService.fetchDailyBackdrops();
    if (!mounted || fresh.isEmpty) return;
    setState(() {
      _bingImageUrl = fresh[prefs.backdropIndex % fresh.length].imageUrl;
    });
  }

  void _resetCollapseTimer() {
    _collapseTimer?.cancel();
    final sec = widget.deviceSettings.autoCollapseSeconds;
    if (!_isFullDeck || _deckEditMode || sec <= 0) return;
    _collapseTimer = Timer(Duration(seconds: sec), () {
      if (mounted && _isFullDeck && !_deckEditMode) {
        setState(() => _isFullDeck = false);
      }
    });
  }

  void _openFullDeck() {
    if (_isFullDeck) {
      _resetCollapseTimer();
      return;
    }
    setState(() => _isFullDeck = true);
    _resetCollapseTimer();
  }

  void _toggleFullDeck() {
    setState(() => _isFullDeck = !_isFullDeck);
    if (_isFullDeck) {
      _resetCollapseTimer();
    } else {
      _collapseTimer?.cancel();
    }
  }

  Future<void> _openUnifiedSettings() async {
    final prefs = await widget.standbyService.loadPreferences();
    if (!mounted) return;
    await showUnifiedSettingsSheet(
      context: context,
      initialStandby: prefs,
      initialDevice: widget.deviceSettings,
      isHostConnected: true,
      hasSavedHost: true,
      onStandbyChanged: (next) {
        widget.standbyService.savePreferences(next);
        setState(() => _prefs = next);
      },
      onDeviceChanged: widget.onDeviceSettingsChanged,
      onRefreshWeatherAndPhotos: () async {
        final fresh =
            await widget.standbyService.fetchDailyBackdrops(force: true);
        if (mounted && fresh.isNotEmpty) {
          setState(() {
            _bingImageUrl = fresh[_prefs.backdropIndex % fresh.length].imageUrl;
          });
        }
        await _loadAnimeWallpaper(force: true);
      },
      onRefreshDeck: () {
        widget.client.refreshDeck();
        widget.client.fetchMixer();
      },
      idleTheme: widget.client.idleTheme.value,
      onRefreshIdleTheme: () async {
        await widget.client.fetchIdleTheme(refresh: true);
      },
      onDisconnect: widget.onDisconnect,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hostName = widget.client.credentials?.hostName ?? 'DeskDeck';
    final showCompactDeck = !_isFullDeck && !_deckEditMode;
    final clusterScale = widget.deviceSettings.idleClusterScale.clamp(0.35, 0.85);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final (cols, rows) =
        gridDimensionsForScale(widget.deviceSettings.gridScale, isLandscape);

    return ValueListenableBuilder<IdleThemeSpec?>(
      valueListenable: widget.client.idleTheme,
      builder: (context, activeTheme, _) {
        final spec = IdleThemeSpec.resolve(
          activeTheme,
          widget.deviceSettings.themeOverrideId,
        );
        final preset = spec.layoutPreset;
        final pcWpUrl = widget.client
            .wallpaperUrl(cacheBust: spec.wallpaperEtag);
        final isImageBg = widget.deviceSettings.deckBackground ==
                DeckBackgroundStyle.windowsPc ||
            widget.deviceSettings.deckBackground ==
                DeckBackgroundStyle.bingDaily ||
            widget.deviceSettings.deckBackground ==
                DeckBackgroundStyle.animeOnline;
        final effectiveBgStyle =
            (isImageBg && spec.wallpaperEtag.isNotEmpty)
                ? DeckBackgroundStyle.windowsPc
                : widget.deviceSettings.deckBackground;

        return Scaffold(
          body: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) {
              if (_isFullDeck) _resetCollapseTimer();
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                DeckBackgroundLayer(
                  style: effectiveBgStyle,
                  bingImageUrl: _bingImageUrl,
                  pcWallpaperUrl: pcWpUrl,
                  animeImageUrl: _animeImageUrl,
                  authHeaders: widget.client.authHeaders,
                  scrimOpacity: showCompactDeck ? spec.scrimOpacity : 0.46,
                ),
                if (showCompactDeck) AmbientCanvas(effect: _prefs.ambientEffect),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final maxW = constraints.maxWidth;
                      final maxH = constraints.maxHeight;

                      const gap = 6.0;
                      const padH = 18.0;
                      const padV = 28.0;
                      final cellSide = math.max(
                        24.0,
                        math.min(
                          (maxW * clusterScale - padH - gap * (cols - 1)) /
                              cols,
                          (maxH - padV - gap * (rows - 1)) / rows,
                        ),
                      );
                      final compactW =
                          (cellSide * cols + gap * (cols - 1) + padH)
                              .clamp(120.0, maxW);
                      final compactH =
                          (cellSide * rows + gap * (rows - 1) + padV)
                              .clamp(90.0, maxH);

                      final onLeft = preset.isClusterOnLeft;
                      final clusterLeft = showCompactDeck
                          ? (onLeft ? 8.0 : maxW - compactW - 8.0)
                          : 0.0;
                      final clusterTop = showCompactDeck
                          ? (preset.isBottomCorner
                              ? (maxH - compactH - 6.0).clamp(0.0, maxH)
                              : ((maxH - compactH) / 2).clamp(0.0, maxH))
                          : 0.0;

                      final panelW = (maxW - compactW - 14.0).clamp(110.0, maxW);
                      final panelLeft = showCompactDeck
                          ? (onLeft ? compactW + 10.0 : 0.0)
                          : (onLeft ? maxW : -panelW);

                      return Stack(
                        children: [
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            left: panelLeft,
                            top: 0,
                            width: panelW,
                            height: maxH,
                            child: IgnorePointer(
                              ignoring: !showCompactDeck,
                              child: AnimatedOpacity(
                                opacity: showCompactDeck ? 1.0 : 0.0,
                                duration: const Duration(milliseconds: 220),
                                child: IdleWidgetPanel(
                                  clockStyle: _prefs.clockStyle,
                                  themeSpec: spec,
                                  alignRight: onLeft,
                                  alignTop: preset.isBottomCorner,
                                  onWakeFullDeck: _openFullDeck,
                                ),
                              ),
                            ),
                          ),
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            left: clusterLeft,
                            top: clusterTop,
                            width: showCompactDeck ? compactW : maxW,
                            height: showCompactDeck ? compactH : maxH,
                            child: DeckScreen(
                              client: widget.client,
                              gridScale: widget.deviceSettings.gridScale,
                              deckBackground:
                                  widget.deviceSettings.deckBackground,
                              bingImageUrl: _bingImageUrl,
                              useSharedBackground: true,
                              compact: showCompactDeck,
                              tileSurfaceColor: spec.surfaceColor,
                              onWakeFullDeck: _openFullDeck,
                              onEditModeChanged: (editing) {
                                setState(() => _deckEditMode = editing);
                                if (editing) {
                                  _collapseTimer?.cancel();
                                } else {
                                  _resetCollapseTimer();
                                }
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                PullDownHeader(
                  isOpen: _headerOpen,
                  onToggle: (open) => setState(() => _headerOpen = open),
                  isHostConnected: true,
                  connectionPhase: widget.client.connectionPhase,
                  hostName: hostName,
                  deviceSettings: widget.deviceSettings,
                  onDeviceSettingsChanged: widget.onDeviceSettingsChanged,
                  isIdle: !_isFullDeck,
                  onToggleIdle: _deckEditMode ? null : _toggleFullDeck,
                  surfaceColor: spec.surfaceColor,
                  borderColor: spec.borderColor,
                  onOpenSettings: _openUnifiedSettings,
                  onDisconnect: widget.onDisconnect,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
