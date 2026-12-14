import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/network/lan_discovery.dart';
import 'package:deskdeck_mobile/core/platform/device_channel.dart';
import 'package:deskdeck_mobile/core/storage/connection_store.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/connect/widgets/pin_pad_widget.dart';

enum _ConnectPaneMode { list, manualIp, pin }

/// Shows a sleek floating top banner toast that auto-dismisses after [duration].
void showTopPopupToast(
  BuildContext context,
  String message, {
  bool isError = true,
  Duration duration = const Duration(seconds: 3),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned(
      top: 18,
      left: 24,
      right: 24,
      child: IgnorePointer(
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 460),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isError
                    ? const Color(0xEB7F1D1D)
                    : const Color(0xEB14532D),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isError ? AppColors.accentRed : AppColors.accentGreen,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isError
                        ? Icons.error_outline_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 17,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  Timer(duration, () {
    if (entry.mounted) entry.remove();
  });
}

class StandbyConnectPane extends StatefulWidget {
  const StandbyConnectPane({
    super.key,
    required this.client,
    required this.hasSavedHost,
    this.savedIp = '',
    this.savedPort = 8765,
    this.statusError,
    this.onRetrySavedHost,
    this.onPaired,
  });

  final DeskClient? client;
  final bool hasSavedHost;
  final String savedIp;
  final int savedPort;
  final String? statusError;
  final VoidCallback? onRetrySavedHost;
  final Future<void> Function(HostCredentials creds)? onPaired;

  @override
  State<StandbyConnectPane> createState() => _StandbyConnectPaneState();
}

class _StandbyConnectPaneState extends State<StandbyConnectPane> {
  final LanDiscovery _discovery = LanDiscovery();
  final ConnectionStore _store = ConnectionStore();
  List<DiscoveredHost> _hosts = const [];
  _ConnectPaneMode _mode = _ConnectPaneMode.list;
  DiscoveredHost? _pinTarget;
  String _manualIp = '';
  String _pin = '';
  bool _scanning = false;
  bool _pairing = false;

  @override
  void initState() {
    super.initState();
    _manualIp = widget.savedIp.isNotEmpty ? widget.savedIp : '192.168.1.';
    _scanLan();
    if (widget.statusError != null && widget.statusError!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showTopPopupToast(context, widget.statusError!);
      });
    }
  }

  @override
  void didUpdateWidget(covariant StandbyConnectPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.statusError != oldWidget.statusError &&
        widget.statusError != null &&
        widget.statusError!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showTopPopupToast(context, widget.statusError!);
      });
    }
  }

  Future<void> _scanLan() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    try {
      final found = await _discovery.scan();
      if (!mounted) return;
      setState(() => _hosts = found);
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  List<DiscoveredHost> _mergedHosts() {
    final list = List<DiscoveredHost>.from(_hosts);
    if (widget.hasSavedHost && widget.savedIp.isNotEmpty) {
      final idx = list.indexWhere(
        (h) => h.ip == widget.savedIp && h.port == widget.savedPort,
      );
      if (idx > 0) {
        final saved = list.removeAt(idx);
        list.insert(0, saved);
      } else if (idx == -1) {
        list.insert(
          0,
          DiscoveredHost(
            ip: widget.savedIp,
            port: widget.savedPort,
            name: 'PC đã tin tưởng',
          ),
        );
      }
    }
    return list;
  }

  void _selectHost(DiscoveredHost host) {
    if (widget.hasSavedHost &&
        host.ip == widget.savedIp &&
        host.port == widget.savedPort &&
        widget.onRetrySavedHost != null) {
      widget.onRetrySavedHost!();
      return;
    }
    setState(() {
      _pinTarget = host;
      _pin = '';
      _mode = _ConnectPaneMode.pin;
    });
  }

  void _advanceManualIpToPin() {
    final ip = _manualIp.trim();
    final parts = ip.split('.');
    final valid = parts.length == 4 &&
        parts.every((p) {
          final n = int.tryParse(p);
          return n != null && n >= 0 && n <= 255;
        });
    if (!valid) {
      showTopPopupToast(context, 'Địa chỉ IP chưa hợp lệ (VD: 192.168.1.5)');
      return;
    }
    setState(() {
      _pinTarget = DiscoveredHost(ip: ip, port: 8765, name: ip);
      _pin = '';
      _mode = _ConnectPaneMode.pin;
    });
  }

  Future<void> _submitPin() async {
    final target = _pinTarget;
    final client = widget.client;
    if (target == null || client == null || _pairing || _pin.length < 6) return;
    setState(() => _pairing = true);
    try {
      final deviceName = await DeviceChannel.getDeviceName();
      final clientId = await _store.getOrCreateClientId();
      final creds = await client.pair(
        ip: target.ip,
        port: target.port,
        pin: _pin,
        deviceName: deviceName,
        clientId: clientId,
      );
      if (widget.onPaired != null) {
        await widget.onPaired!(creds);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _pin = '');
        showTopPopupToast(context, e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _pairing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xCC111622),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: switch (_mode) {
        _ConnectPaneMode.list => _buildHostListStep(),
        _ConnectPaneMode.manualIp => _buildManualIpPadStep(),
        _ConnectPaneMode.pin => _buildInlinePinStep(),
      },
    );
  }

  Widget _buildHeader(String title, {VoidCallback? onBack, Widget? trailing}) {
    return Row(
      children: [
        if (onBack != null)
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
          )
        else
          const Padding(
            padding: EdgeInsets.only(right: 7),
            child: Icon(Icons.desktop_windows_rounded,
                size: 16, color: AppColors.accentBlue),
          ),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }

  Widget _buildHostListStep() {
    final hosts = _mergedHosts();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          'Kết nối nhanh PC',
          trailing: IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Quét lại LAN',
            onPressed: _scanning ? null : _scanLan,
            icon: _scanning
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, size: 18),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: hosts.isEmpty
              ? Center(
                  child: Text(
                    _scanning
                        ? 'Đang quét PC cùng Wi-Fi...'
                        : 'Chưa thấy Host đang chạy trên LAN',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: hosts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final h = hosts[i];
                    final isTrusted = widget.hasSavedHost &&
                        h.ip == widget.savedIp &&
                        h.port == widget.savedPort;
                    return InkWell(
                      onTap: () => _selectHost(h),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 9),
                        decoration: BoxDecoration(
                          color: isTrusted
                              ? AppColors.accentGreen.withAlpha(24)
                              : AppColors.bgSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isTrusted
                                ? AppColors.accentGreen
                                : AppColors.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isTrusted
                                  ? Icons.verified_user_rounded
                                  : Icons.computer_rounded,
                              size: 18,
                              color: isTrusted
                                  ? AppColors.accentGreen
                                  : AppColors.accentBlue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    h.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${h.ip}:${h.port}${isTrusted ? ' • Đã tin tưởng (vào ngay)' : ''}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isTrusted
                                          ? AppColors.accentGreen
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, size: 18),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => setState(() => _mode = _ConnectPaneMode.manualIp),
          icon: const Icon(Icons.dialpad_rounded, size: 15),
          label: const Text('Nhập IP & PIN thủ công',
              style: TextStyle(fontSize: 12)),
        ),
      ],
    );
  }

  Widget _buildManualIpPadStep() {
    Widget ipKey(String label, {VoidCallback? onTap, IconData? icon}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(2.5),
          child: Material(
            color: AppColors.bgSurface,
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () {
                HapticFeedback.selectionClick();
                if (onTap != null) {
                  onTap();
                } else if (_manualIp.length < 15) {
                  setState(() => _manualIp += label);
                }
              },
              child: Center(
                child: icon != null
                    ? Icon(icon, size: 17, color: AppColors.textPrimary)
                    : Text(
                        label,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          'Nhập IP máy tính',
          onBack: () => setState(() => _mode = _ConnectPaneMode.list),
          trailing: FilledButton(
            onPressed: _advanceManualIpToPin,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(0, 30),
            ),
            child: const Text('Tiếp → PIN', style: TextStyle(fontSize: 11.5)),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.bgBase,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.accentBlue.withAlpha(140)),
          ),
          child: Text(
            _manualIp.isEmpty ? '192.168.1.x' : _manualIp,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: _manualIp.isEmpty
                  ? AppColors.textSecondary
                  : AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Column(
            children: [
              Expanded(child: Row(children: [ipKey('1'), ipKey('2'), ipKey('3')])),
              Expanded(child: Row(children: [ipKey('4'), ipKey('5'), ipKey('6')])),
              Expanded(child: Row(children: [ipKey('7'), ipKey('8'), ipKey('9')])),
              Expanded(
                child: Row(
                  children: [
                    ipKey('.'),
                    ipKey('0'),
                    ipKey(
                      '',
                      icon: Icons.backspace_outlined,
                      onTap: () {
                        if (_manualIp.isNotEmpty) {
                          setState(() => _manualIp =
                              _manualIp.substring(0, _manualIp.length - 1));
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInlinePinStep() {
    final target = _pinTarget!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          'Nhập PIN: ${target.name} (${target.ip})',
          onBack: _pairing
              ? null
              : () => setState(() => _mode = _ConnectPaneMode.list),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: PinPadWidget(
            pin: _pin,
            enabled: !_pairing,
            compact: true,
            onChanged: (val) => setState(() => _pin = val),
            onCompleted: _submitPin,
          ),
        ),
      ],
    );
  }
}
