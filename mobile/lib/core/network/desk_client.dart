import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';

class DeskApiException implements Exception {
  DeskApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class DeskClient {
  DeskClient() : _http = HttpClient()..connectionTimeout = const Duration(seconds: 4);

  final HttpClient _http;

  final ValueNotifier<ConnectionPhase> connectionPhase =
      ValueNotifier<ConnectionPhase>(ConnectionPhase.disconnected);
  final ValueNotifier<VolumeState> volumeState =
      ValueNotifier<VolumeState>(const VolumeState(level: 50, muted: false));
  final ValueNotifier<DeckSnapshot?> deckSnapshot =
      ValueNotifier<DeckSnapshot?>(null);
  final ValueNotifier<String?> lastActionFeedback = ValueNotifier<String?>(null);
  final ValueNotifier<PcContext> pcContext =
      ValueNotifier<PcContext>(const PcContext());
  final ValueNotifier<MixerState> mixerState =
      ValueNotifier<MixerState>(const MixerState());
  final ValueNotifier<List<ActionCatalogEntry>> catalogActions =
      ValueNotifier<List<ActionCatalogEntry>>(const []);
  final ValueNotifier<List<PresetEntry>> catalogPresets =
      ValueNotifier<List<PresetEntry>>(const []);
  final ValueNotifier<List<String>> hostIcons =
      ValueNotifier<List<String>>(const []);
  final ValueNotifier<IdleThemeSpec?> idleTheme =
      ValueNotifier<IdleThemeSpec?>(null);

  HostCredentials? _creds;
  WebSocket? _ws;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  int _reconnectAttempt = 0;
  bool _disposed = false;
  bool _manuallyClosed = false;

  HostCredentials? get credentials => _creds;

  Map<String, String> get authHeaders {
    final token = _creds?.token ?? '';
    return {'Authorization': 'Bearer $token'};
  }

  String iconUrl(String name) {
    final base = _creds?.httpBase ?? '';
    return '$base/api/v1/icons/$name';
  }

  String wallpaperUrl({String? cacheBust}) {
    final base = _creds?.httpBase ?? '';
    final suffix = (cacheBust != null && cacheBust.isNotEmpty)
        ? '?v=$cacheBust'
        : '';
    return '$base/api/v1/wallpaper$suffix';
  }

  Future<HostCredentials> pair({
    required String ip,
    required int port,
    required String pin,
    String deviceName = 'DeskDeck Android',
    String clientId = '',
  }) async {
    final uri = Uri.parse('http://$ip:$port/api/v1/pair');
    final req = await _http.postUrl(uri);
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode({
      'pin': pin.trim(),
      'deviceName': deviceName,
      if (clientId.isNotEmpty) 'clientId': clientId,
    }));
    final resp = await req.close().timeout(const Duration(seconds: 5));
    final body = await resp.transform(utf8.decoder).join();
    final map = jsonDecode(body) as Map<String, dynamic>;

    if (resp.statusCode != 200) {
      final errObj = map['error'] as Map<String, dynamic>?;
      final msg = errObj?['message'] as String? ?? 'Pairing failed (${resp.statusCode})';
      throw DeskApiException(msg, statusCode: resp.statusCode);
    }

    return HostCredentials(
      ip: ip.trim(),
      port: port,
      token: map['token'] as String,
      hostName: map['hostName'] as String? ?? 'Windows PC',
    );
  }

  Future<void> connect(HostCredentials creds) async {
    _creds = creds;
    _manuallyClosed = false;
    _reconnectTimer?.cancel();
    _reconnectAttempt = 0;
    connectionPhase.value = ConnectionPhase.connecting;

    await fetchDeck();
    await _openSocket();
  }

  Future<void> fetchDeck() async {
    final creds = _creds;
    if (creds == null) return;

    final uri = Uri.parse('${creds.httpBase}/api/v1/deck');
    final req = await _http.getUrl(uri);
    req.headers.set('Authorization', 'Bearer ${creds.token}');
    final resp = await req.close().timeout(const Duration(seconds: 5));
    final body = await resp.transform(utf8.decoder).join();

    if (resp.statusCode == 401) {
      connectionPhase.value = ConnectionPhase.unauthorized;
      throw DeskApiException('Token expired or invalid. Please pair again.', statusCode: 401);
    }
    if (resp.statusCode != 200) {
      throw DeskApiException('Failed to load deck (${resp.statusCode})', statusCode: resp.statusCode);
    }

    final snapshot = DeckSnapshot.fromJson(jsonDecode(body) as Map<String, dynamic>);
    deckSnapshot.value = snapshot;
    volumeState.value = snapshot.volume;
  }

  Future<void> fetchCatalog() async {
    final creds = _creds;
    if (creds == null) return;
    final uri = Uri.parse('${creds.httpBase}/api/v1/catalog');
    final req = await _http.getUrl(uri);
    req.headers.set('Authorization', 'Bearer ${creds.token}');
    final resp = await req.close().timeout(const Duration(seconds: 5));
    if (resp.statusCode != 200) return;
    final map = jsonDecode(await resp.transform(utf8.decoder).join()) as Map<String, dynamic>;

    final rawActions = map['actions'] as List<dynamic>? ?? const [];
    final rawPresets = map['presets'] as List<dynamic>? ?? const [];
    final rawIcons = map['icons'] as List<dynamic>? ?? const [];
    catalogActions.value = rawActions
        .whereType<Map<String, dynamic>>()
        .map(ActionCatalogEntry.fromJson)
        .toList(growable: false);
    catalogPresets.value = rawPresets
        .whereType<Map<String, dynamic>>()
        .map(PresetEntry.fromJson)
        .toList(growable: false);
    hostIcons.value = rawIcons.whereType<String>().toList(growable: false);
  }

  Future<void> fetchMixer() async {
    final creds = _creds;
    if (creds == null) return;
    final uri = Uri.parse('${creds.httpBase}/api/v1/mixer');
    final req = await _http.getUrl(uri);
    req.headers.set('Authorization', 'Bearer ${creds.token}');
    final resp = await req.close().timeout(const Duration(seconds: 5));
    if (resp.statusCode != 200) return;
    final map = jsonDecode(await resp.transform(utf8.decoder).join()) as Map<String, dynamic>;
    mixerState.value = MixerState.fromJson(map);
  }

  Future<IdleThemeSpec?> fetchIdleTheme({bool refresh = false}) async {
    final creds = _creds;
    if (creds == null) return null;
    try {
      final q = refresh ? '?refresh=1' : '';
      final uri = Uri.parse('${creds.httpBase}/api/v1/idle-theme$q');
      final req = await _http.getUrl(uri);
      req.headers.set('Authorization', 'Bearer ${creds.token}');
      final resp = await req.close().timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) return null;
      final map =
          jsonDecode(await resp.transform(utf8.decoder).join()) as Map<String, dynamic>;
      final spec = IdleThemeSpec.fromJson(map);
      idleTheme.value = spec;
      return spec;
    } catch (_) {
      return null;
    }
  }

  Future<IdleThemeSpec?> setWallpaperSource({
    required String source,
    int animeIntervalMinutes = 60,
  }) async {
    final creds = _creds;
    if (creds == null) return null;
    try {
      final uri = Uri.parse('${creds.httpBase}/api/v1/wallpaper/source');
      final req = await _http.putUrl(uri);
      req.headers.set('Authorization', 'Bearer ${creds.token}');
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'source': source,
        'animeIntervalMinutes': animeIntervalMinutes,
      }));
      final resp = await req.close().timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) return null;
      final map =
          jsonDecode(await resp.transform(utf8.decoder).join()) as Map<String, dynamic>;
      final specJson = map['spec'] as Map<String, dynamic>?;
      if (specJson != null) {
        final spec = IdleThemeSpec.fromJson(specJson);
        idleTheme.value = spec;
        return spec;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveButtons(List<DeckButton> buttons) async {
    final creds = _creds;
    if (creds == null) return;
    final uri = Uri.parse('${creds.httpBase}/api/v1/deck/buttons');
    final req = await _http.putUrl(uri);
    req.headers.contentType = ContentType.json;
    req.headers.set('Authorization', 'Bearer ${creds.token}');
    req.write(jsonEncode({'buttons': buttons.map((b) => b.toJson()).toList()}));
    final resp = await req.close().timeout(const Duration(seconds: 5));
    final body = await resp.transform(utf8.decoder).join();
    final map = jsonDecode(body) as Map<String, dynamic>;
    if (resp.statusCode != 200) {
      final errObj = map['error'] as Map<String, dynamic>?;
      throw DeskApiException(
        errObj?['message'] as String? ?? 'Failed to save buttons',
        statusCode: resp.statusCode,
      );
    }
    final snapshot = DeckSnapshot.fromJson(map);
    deckSnapshot.value = snapshot;
  }

  Future<void> _openSocket() async {
    final creds = _creds;
    if (creds == null || _disposed || _manuallyClosed) return;

    _heartbeatTimer?.cancel();
    await _ws?.close();
    _ws = null;

    try {
      final ws = await WebSocket.connect(
        creds.wsUrl,
        headers: {'Authorization': 'Bearer ${creds.token}'},
      ).timeout(const Duration(seconds: 5));

      if (_disposed || _manuallyClosed) {
        await ws.close();
        return;
      }

      _ws = ws;
      _reconnectAttempt = 0;
      connectionPhase.value = ConnectionPhase.connected;

      _heartbeatTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        _sendJson({'type': 'ping'});
      });

      ws.listen(
        _handleMessage,
        onDone: _handleSocketClosed,
        onError: (_) => _handleSocketClosed(),
        cancelOnError: true,
      );
    } catch (_) {
      _handleSocketClosed();
    }
  }

  void _handleMessage(dynamic raw) {
    if (raw is! String) return;
    try {
      final msg = jsonDecode(raw) as Map<String, dynamic>;
      final type = msg['type'] as String?;

      if (type == 'welcome' || type == 'volume_state') {
        final volJson = msg['volume'] as Map<String, dynamic>?;
        if (volJson != null) {
          volumeState.value = VolumeState.fromJson(volJson);
        }
        final ctxJson = msg['context'] as Map<String, dynamic>?;
        if (ctxJson != null) {
          pcContext.value = PcContext.fromJson(ctxJson);
        }
      } else if (type == 'pc_context') {
        final ctxJson = msg['context'] as Map<String, dynamic>?;
        if (ctxJson != null) {
          pcContext.value = PcContext.fromJson(ctxJson);
        }
      } else if (type == 'action_result') {
        final volJson = msg['volume'] as Map<String, dynamic>?;
        if (volJson != null) {
          volumeState.value = VolumeState.fromJson(volJson);
        }
        final feedback = msg['message'] as String?;
        if (feedback != null && feedback.isNotEmpty) {
          lastActionFeedback.value = feedback;
        }
      } else if (type == 'deck_state') {
        final deckJson = msg['deck'] as Map<String, dynamic>?;
        if (deckJson != null) {
          final snapshot = DeckSnapshot.fromJson(deckJson);
          deckSnapshot.value = snapshot;
          volumeState.value = snapshot.volume;
        }
      } else if (type == 'idle_theme') {
        final specJson = msg['spec'] as Map<String, dynamic>?;
        if (specJson != null) {
          idleTheme.value = IdleThemeSpec.fromJson(specJson);
        }
      }
    } catch (_) {}
  }

  void _handleSocketClosed() {
    _heartbeatTimer?.cancel();
    _ws = null;
    if (_disposed || _manuallyClosed) {
      connectionPhase.value = ConnectionPhase.disconnected;
      return;
    }
    if (connectionPhase.value == ConnectionPhase.unauthorized) {
      return;
    }

    connectionPhase.value = ConnectionPhase.reconnecting;
    final delaySec = (1 << _reconnectAttempt).clamp(1, 10);
    _reconnectAttempt = (_reconnectAttempt + 1).clamp(0, 4);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySec), _openSocket);
  }

  void _sendJson(Map<String, dynamic> payload) {
    final ws = _ws;
    if (ws == null || ws.readyState != WebSocket.open) return;
    ws.add(jsonEncode(payload));
  }

  void triggerButton(String buttonId) {
    _sendJson({'type': 'trigger', 'buttonId': buttonId});
  }

  void setVolume(int level) {
    final clamped = level.clamp(0, 100);
    volumeState.value = VolumeState(level: clamped, muted: clamped == 0 && volumeState.value.muted);
    _sendJson({'type': 'volume_set', 'level': clamped});
  }

  void setAppVolume(String appId, int level) {
    _sendJson({'type': 'app_volume_set', 'app': appId, 'level': level.clamp(0, 100)});
  }

  void setMonitorBrightness(int monitorId, int level) {
    _sendJson({'type': 'monitor_brightness_set', 'monitor': monitorId, 'level': level.clamp(0, 100)});
  }

  Future<void> refreshDeck() async {
    try {
      await fetchDeck();
    } catch (_) {
      _sendJson({'type': 'refresh_deck'});
    }
  }

  Future<void> disconnect() async {
    _manuallyClosed = true;
    _heartbeatTimer?.cancel();
    _reconnectTimer?.cancel();
    await _ws?.close();
    _ws = null;
    _creds = null;
    deckSnapshot.value = null;
    connectionPhase.value = ConnectionPhase.disconnected;
  }

  void dispose() {
    _disposed = true;
    _manuallyClosed = true;
    _heartbeatTimer?.cancel();
    _reconnectTimer?.cancel();
    _ws?.close();
    _http.close(force: true);
    connectionPhase.dispose();
    volumeState.dispose();
    deckSnapshot.dispose();
    lastActionFeedback.dispose();
    pcContext.dispose();
    mixerState.dispose();
    catalogActions.dispose();
    catalogPresets.dispose();
    hostIcons.dispose();
  }
}
