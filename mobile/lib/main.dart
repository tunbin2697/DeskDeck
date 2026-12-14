import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/platform/device_channel.dart';
import 'package:deskdeck_mobile/core/platform/screen_power_controller.dart';
import 'package:deskdeck_mobile/core/storage/connection_store.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/connect/connect_screen.dart';
import 'package:deskdeck_mobile/features/home/home_shell.dart';
import 'package:deskdeck_mobile/features/standby/services/standby_service.dart';
import 'package:deskdeck_mobile/features/standby/standby_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Strict RAM cap for low-memory devices (Realme C12: 3GB RAM)
  PaintingBinding.instance.imageCache.maximumSize = 20;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 32 << 20;

  // Landscape-first & always fullscreen desk appliance mode
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  runApp(const DeskDeckApp());
}

enum _AppView { standby, connect, home }

class DeskDeckApp extends StatefulWidget {
  const DeskDeckApp({super.key});

  @override
  State<DeskDeckApp> createState() => _DeskDeckAppState();
}

class _DeskDeckAppState extends State<DeskDeckApp> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final ConnectionStore _store = ConnectionStore();
  final DeskClient _client = DeskClient();
  final StandbyService _standbyService = StandbyService();
  final ScreenPowerController _powerController = ScreenPowerController();

  bool _booting = true;
  bool _hasSavedHost = false;
  _AppView _view = _AppView.standby;
  DeviceSettings _deviceSettings = const DeviceSettings();
  String? _bootError;
  String _lastIp = '';
  int _lastPort = 8765;
  StreamSubscription<({double brightness, bool isAuto})>? _brightnessSub;
  Timer? _disconnectReturnTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _client.connectionPhase.addListener(_onPhaseChanged);
    _brightnessSub = DeviceChannel.brightnessStream.listen(_onSystemBrightness);
    _restoreSession();
  }

  @override
  void dispose() {
    _disconnectReturnTimer?.cancel();
    _brightnessSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _client.connectionPhase.removeListener(_onPhaseChanged);
    _powerController.dispose();
    _client.dispose();
    _standbyService.dispose();
    super.dispose();
  }

  void _onSystemBrightness(({double brightness, bool isAuto}) sys) {
    if (!mounted) return;
    if ((sys.brightness - _deviceSettings.manualBrightness).abs() > 0.02 ||
        !_deviceSettings.autoBrightnessEnabled) {
      final next = _deviceSettings.copyWith(
        autoBrightnessEnabled: true,
        manualBrightness: sys.brightness,
      );
      setState(() => _deviceSettings = next);
      _powerController.apply(next);
      _store.saveDeviceSettings(next);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      _powerController.apply(_deviceSettings);
      _syncSystemBrightnessIfAuto();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // Restore system screen timeout when leaving app; keep brightness persistent
      DeviceChannel.setWakelock(false);
    }
  }

  Future<void> _syncSystemBrightnessIfAuto() async {
    if (!_deviceSettings.autoBrightnessEnabled) return;
    final sys = await DeviceChannel.getSystemBrightness();
    if (!mounted || sys == null) return;
    if ((sys.brightness - _deviceSettings.manualBrightness).abs() > 0.03) {
      final next = _deviceSettings.copyWith(manualBrightness: sys.brightness);
      setState(() => _deviceSettings = next);
      _store.saveDeviceSettings(next);
    }
  }

  void _onPhaseChanged() {
    final phase = _client.connectionPhase.value;
    if (phase == ConnectionPhase.connected) {
      _disconnectReturnTimer?.cancel();
      _disconnectReturnTimer = null;
      if (mounted && _view == _AppView.standby && _hasSavedHost) {
        setState(() {
          _view = _AppView.home;
          _bootError = null;
        });
      }
      return;
    }

    if (phase == ConnectionPhase.unauthorized) {
      _disconnectReturnTimer?.cancel();
      _handleDisconnect(
        error: 'Thiết bị đã bị thu hồi hoặc token hết hạn. Vui lòng nhập PIN lại.',
        clearCredentials: true,
      );
      return;
    }

    if ((phase == ConnectionPhase.reconnecting ||
            phase == ConnectionPhase.disconnected) &&
        _view == _AppView.home) {
      _disconnectReturnTimer ??= Timer(const Duration(seconds: 5), () {
        _disconnectReturnTimer = null;
        final cur = _client.connectionPhase.value;
        if (mounted &&
            _view == _AppView.home &&
            cur != ConnectionPhase.connected) {
          setState(() {
            _view = _AppView.standby;
            _bootError = 'Mất kết nối với PC — Tự động kết nối lại khi PC mở.';
          });
        }
      });
    }
  }

  Future<void> _restoreSession() async {
    final deviceSettings = await _store.loadDeviceSettings();
    final saved = await _store.load();
    _deviceSettings = deviceSettings;
    _powerController.apply(deviceSettings);

    if (saved == null) {
      if (mounted) {
        setState(() {
          _booting = false;
          _hasSavedHost = false;
          _view = _AppView.standby;
        });
      }
      return;
    }

    _lastIp = saved.ip;
    _lastPort = saved.port;
    _hasSavedHost = true;
    try {
      await _client.connect(saved);
      if (mounted) {
        setState(() {
          _view = _AppView.home;
          _booting = false;
        });
      }
    } on DeskApiException catch (e) {
      if (e.statusCode == 401) {
        await _store.clear();
        if (mounted) {
          setState(() {
            _hasSavedHost = false;
            _view = _AppView.standby;
            _booting = false;
            _bootError = 'Token đã hết hạn hoặc bị thu hồi — vui lòng nhập PIN ghép đôi lại.';
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _view = _AppView.standby;
          _booting = false;
          _bootError = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _view = _AppView.standby;
          _booting = false;
          _bootError = e.toString();
        });
      }
    }
  }

  Future<void> _retrySavedHost() async {
    final saved = await _store.load();
    if (saved == null) {
      if (mounted) setState(() => _hasSavedHost = false);
      return;
    }
    try {
      await _client.connect(saved);
      if (!mounted) return;
      setState(() {
        _view = _AppView.home;
        _bootError = null;
      });
    } on DeskApiException catch (e) {
      if (e.statusCode == 401) {
        await _store.clear();
        if (mounted) {
          setState(() {
            _hasSavedHost = false;
            _bootError = 'Token đã bị thu hồi — chạm vào PC để nhập PIN mới.';
          });
        }
        return;
      }
      if (mounted) {
        setState(() => _bootError = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _bootError = 'Không tìm thấy PC tại ${saved.ip}:${saved.port}');
      }
    }
  }

  Future<void> _handlePaired(HostCredentials creds) async {
    await _store.save(creds);
    await _client.connect(creds);
    if (!mounted) return;
    setState(() {
      _view = _AppView.home;
      _hasSavedHost = true;
      _bootError = null;
      _lastIp = creds.ip;
      _lastPort = creds.port;
    });
  }

  Future<void> _handleDisconnect({
    String? error,
    bool clearCredentials = false,
  }) async {
    await _client.disconnect();
    if (clearCredentials) {
      await _store.clear();
    }
    if (!mounted) return;
    setState(() {
      if (clearCredentials) _hasSavedHost = false;
      _view = _AppView.standby;
      _bootError = error;
    });
  }

  void _updateDeviceSettings(DeviceSettings next) {
    setState(() => _deviceSettings = next);
    _store.saveDeviceSettings(next);
    _powerController.apply(next);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DeskDeck',
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      theme: buildDeskDeckTheme(),
      home: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _powerController.onUserInteraction(_deviceSettings),
        child: _buildHome(),
      ),
    );
  }

  Widget _buildHome() {
    if (_booting) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    switch (_view) {
      case _AppView.home:
        return HomeShell(
          client: _client,
          standbyService: _standbyService,
          deviceSettings: _deviceSettings,
          onDeviceSettingsChanged: _updateDeviceSettings,
          onDisconnect: () => _handleDisconnect(),
        );
      case _AppView.connect:
        return ConnectScreen(
          client: _client,
          onPaired: _handlePaired,
          onBackToStandby: () => setState(() => _view = _AppView.standby),
          initialIp: _lastIp,
          initialPort: _lastPort,
          initialError: _bootError,
        );
      case _AppView.standby:
        return Scaffold(
          body: StandbyScreen(
            service: _standbyService,
            deviceSettings: _deviceSettings,
            onDeviceSettingsChanged: _updateDeviceSettings,
            isHostConnected: false,
            hasSavedHost: _hasSavedHost,
            client: _client,
            savedIp: _lastIp,
            savedPort: _lastPort,
            statusError: _bootError,
            onPaired: _handlePaired,
            onOpenConnect: () => setState(() => _view = _AppView.connect),
            onRetrySavedHost: _retrySavedHost,
          ),
        );
    }
  }
}
