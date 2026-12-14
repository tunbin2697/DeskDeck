import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:deskdeck_mobile/core/models/deck_models.dart';

class LanDiscovery {
  static const int defaultDiscoveryPort = 53841;
  static const String magicPayload = 'DESKDECK_DISCOVER';

  Future<List<DiscoveredHost>> scan({
    int discoveryPort = defaultDiscoveryPort,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final results = <String, DiscoveredHost>{};
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;

      final payload = utf8.encode(magicPayload);
      socket.send(payload, InternetAddress('255.255.255.255'), discoveryPort);

      final completer = Completer<void>();
      late final StreamSubscription<RawSocketEvent> sub;
      sub = socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = socket?.receive();
        if (dg == null) return;
        try {
          final jsonMap = jsonDecode(utf8.decode(dg.data));
          if (jsonMap is Map<String, dynamic> &&
              jsonMap['service'] == 'deskdeck') {
            final ip = dg.address.address;
            final port = (jsonMap['port'] as num?)?.toInt() ?? 8765;
            final name = jsonMap['name'] as String? ?? 'Windows PC';
            results['$ip:$port'] = DiscoveredHost(ip: ip, port: port, name: name);
          }
        } catch (_) {
          // Ignore malformed broadcast replies
        }
      });

      Future<void>.delayed(timeout, () {
        if (!completer.isCompleted) completer.complete();
      });

      await completer.future;
      await sub.cancel();
    } catch (_) {
      // Broadcast may be unavailable in restricted networks
    } finally {
      socket?.close();
    }

    return results.values.toList(growable: false);
  }
}
