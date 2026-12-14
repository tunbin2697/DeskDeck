import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/features/home/widgets/pull_down_header.dart';
import 'package:deskdeck_mobile/features/home/widgets/unified_settings_sheet.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';
import 'package:deskdeck_mobile/features/standby/services/standby_service.dart';
import 'package:deskdeck_mobile/features/standby/widgets/ambient_canvas.dart';
import 'package:deskdeck_mobile/features/standby/widgets/standby_connect_pane.dart';
import 'package:deskdeck_mobile/features/standby/widgets/standby_widgets.dart';

class StandbyScreen extends StatefulWidget {
  const StandbyScreen({
    super.key,
    required this.service,
    required this.deviceSettings,
    required this.onDeviceSettingsChanged,
    required this.isHostConnected,
    required this.hasSavedHost,
    required this.onOpenConnect,
    this.client,
    this.savedIp = '',
    this.savedPort = 8765,
    this.statusError,
    this.onPaired,
    this.useSharedBackground = false,
    this.pcContext,
    this.onReturnToDeck,
    this.onRetrySavedHost,
    this.onOpenEditor,
    this.onRefreshDeck,
    this.onDisconnect,
    this.onAutoIdleMinutesChanged,
  });

  final StandbyService service;
  final DeviceSettings deviceSettings;
  final ValueChanged<DeviceSettings> onDeviceSettingsChanged;
  final bool isHostConnected;
  final bool hasSavedHost;
  final VoidCallback onOpenConnect;
  final DeskClient? client;
  final String savedIp;
  final int savedPort;
  final String? statusError;
  final Future<void> Function(HostCredentials creds)? onPaired;
  final bool useSharedBackground;
  final ValueNotifier<PcContext>? pcContext;
  final VoidCallback? onReturnToDeck;
  final VoidCallback? onRetrySavedHost;
  final VoidCallback? onOpenEditor;
  final VoidCallback? onRefreshDeck;
  final VoidCallback? onDisconnect;
  final ValueChanged<int>? onAutoIdleMinutesChanged;

  @override
  State<StandbyScreen> createState() => _StandbyScreenState();
}

class _StandbyScreenState extends State<StandbyScreen> {
  StandbyPreferences _prefs = const StandbyPreferences();
  List<DailyBackdrop> _backdrops = const [];
  WeatherSnapshot? _weather;
  bool _weatherLoading = true;
  bool _controlsVisible = true;
  bool _headerOpen = false;
  Timer? _weatherTimer;

  @override
  void initState() {
    super.initState();
    _initData();
    _weatherTimer = Timer.periodic(const Duration(minutes: 30), (_) {
      _refreshWeather();
    });
  }

  @override
  void dispose() {
    _weatherTimer?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    final loadedPrefs = await widget.service.loadPreferences();
    final cachedBackdrops = await widget.service.loadCachedBackdrops();
    final city = kCityPresets[loadedPrefs.cityIndex];
    final cachedWeather = await widget.service.loadCachedWeather(city.name);

    if (!mounted) return;
    setState(() {
      _prefs = loadedPrefs;
      _backdrops = cachedBackdrops;
      _weather = cachedWeather;
    });
    widget.onAutoIdleMinutesChanged?.call(loadedPrefs.autoIdleMinutes);

    await _refreshNetworkData();
  }

  Future<void> _refreshNetworkData({bool force = false}) async {
    final city = kCityPresets[_prefs.cityIndex];
    final results = await Future.wait<dynamic>([
      widget.service.fetchDailyBackdrops(force: force),
      widget.service.fetchWeather(city, force: force),
    ]);
    if (!mounted) return;
    setState(() {
      final fetchedBackdrops = results[0] as List<DailyBackdrop>;
      if (fetchedBackdrops.isNotEmpty) _backdrops = fetchedBackdrops;
      _weather = (results[1] as WeatherSnapshot?) ?? _weather;
      _weatherLoading = false;
    });
  }

  Future<void> _refreshWeather({bool force = false}) async {
    setState(() => _weatherLoading = true);
    final city = kCityPresets[_prefs.cityIndex];
    final snap = await widget.service.fetchWeather(city, force: force);
    if (!mounted) return;
    setState(() {
      if (snap != null) _weather = snap;
      _weatherLoading = false;
    });
  }

  void _updatePrefs(StandbyPreferences next) {
    final cityChanged = next.cityIndex != _prefs.cityIndex;
    final idleChanged = next.autoIdleMinutes != _prefs.autoIdleMinutes;
    setState(() => _prefs = next);
    widget.service.savePreferences(next);
    if (cityChanged) _refreshWeather(force: true);
    if (idleChanged) {
      widget.onAutoIdleMinutesChanged?.call(next.autoIdleMinutes);
    }
  }

  void _cycleBackdrop() {
    if (_backdrops.isEmpty) return;
    final nextIdx = (_prefs.backdropIndex + 1) % _backdrops.length;
    _updatePrefs(_prefs.copyWith(backdropIndex: nextIdx));
  }

  void _openSettings() {
    showUnifiedSettingsSheet(
      context: context,
      initialStandby: _prefs,
      initialDevice: widget.deviceSettings,
      isHostConnected: widget.isHostConnected,
      hasSavedHost: widget.hasSavedHost,
      onStandbyChanged: _updatePrefs,
      onDeviceChanged: widget.onDeviceSettingsChanged,
      onRefreshWeatherAndPhotos: () => _refreshNetworkData(force: true),
      onCycleBackdrop: _backdrops.length > 1 ? _cycleBackdrop : null,
      onOpenConnect: widget.onOpenConnect,
      onRetrySavedHost: widget.onRetrySavedHost,
      onOpenEditor: widget.onOpenEditor,
      onRefreshDeck: widget.onRefreshDeck,
      onDisconnect: widget.onDisconnect,
    );
  }

  List<Color> _timeGradientColors() {
    final h = DateTime.now().hour;
    if (h >= 5 && h < 11) {
      return const [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF172554)];
    }
    if (h >= 11 && h < 17) {
      return const [Color(0xFF0B1120), Color(0xFF162032), Color(0xFF0F293A)];
    }
    if (h >= 17 && h < 21) {
      return const [Color(0xFF110E1C), Color(0xFF1E1B33), Color(0xFF2B1C2E)];
    }
    return const [Color(0xFF06080D), Color(0xFF0D1321), Color(0xFF111827)];
  }

  @override
  Widget build(BuildContext context) {
    final city = kCityPresets[_prefs.cityIndex];
    final activeBackdrop = _backdrops.isEmpty
        ? null
        : _backdrops[_prefs.backdropIndex % _backdrops.length];
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _controlsVisible = !_controlsVisible),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!widget.useSharedBackground) ...[
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _timeGradientColors(),
                ),
              ),
            ),
            if (_prefs.useDailyPhoto && activeBackdrop != null)
              RepaintBoundary(
                child: Image(
                  image: ResizeImage(
                    NetworkImage(activeBackdrop.imageUrl),
                    width: 720,
                  ),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.low,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(color: Color(0x8A06090F)),
            ),
          ],
          AmbientCanvas(effect: _prefs.ambientEffect),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: isLandscape
                  ? _buildLandscapeBody(city)
                  : _buildPortraitBody(city),
            ),
          ),
          if (!widget.isHostConnected)
            PullDownHeader(
              isOpen: _headerOpen,
              onToggle: (open) => setState(() => _headerOpen = open),
              isHostConnected: false,
              hostName: 'Chưa kết nối',
              deviceSettings: widget.deviceSettings,
              onDeviceSettingsChanged: widget.onDeviceSettingsChanged,
              onOpenSettings: _openSettings,
              controlsVisible: _controlsVisible,
            ),
        ],
      ),
    );
  }

  Widget _buildLandscapeBody(CityPreset city) {
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DeskClockWidget(style: _prefs.clockStyle, compact: false),
                const SizedBox(height: 12),
                WeatherMiniCard(
                  weather: _weather,
                  cityName: city.name,
                  loading: _weatherLoading,
                  onTapCity: () {
                    final next = (_prefs.cityIndex + 1) % kCityPresets.length;
                    _updatePrefs(_prefs.copyWith(cityIndex: next));
                  },
                ),
                const SizedBox(height: 10),
                const PomodoroMiniCard(),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          flex: 5,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: StandbyConnectPane(
              client: widget.client,
              hasSavedHost: widget.hasSavedHost,
              savedIp: widget.savedIp,
              savedPort: widget.savedPort,
              statusError: widget.statusError,
              onRetrySavedHost: widget.onRetrySavedHost,
              onPaired: widget.onPaired,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPortraitBody(CityPreset city) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 28),
          DeskClockWidget(style: _prefs.clockStyle, compact: true),
          const SizedBox(height: 12),
          WeatherMiniCard(
            weather: _weather,
            cityName: city.name,
            loading: _weatherLoading,
            onTapCity: () {
              final next = (_prefs.cityIndex + 1) % kCityPresets.length;
              _updatePrefs(_prefs.copyWith(cityIndex: next));
            },
          ),
          const SizedBox(height: 10),
          const PomodoroMiniCard(),
          const SizedBox(height: 12),
          SizedBox(
            height: 290,
            child: StandbyConnectPane(
              client: widget.client,
              hasSavedHost: widget.hasSavedHost,
              savedIp: widget.savedIp,
              savedPort: widget.savedPort,
              statusError: widget.statusError,
              onRetrySavedHost: widget.onRetrySavedHost,
              onPaired: widget.onPaired,
            ),
          ),
        ],
      ),
    );
  }
}
