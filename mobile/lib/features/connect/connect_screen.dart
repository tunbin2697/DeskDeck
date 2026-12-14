import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/network/lan_discovery.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/connect/widgets/pin_pad_widget.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({
    super.key,
    required this.client,
    required this.onPaired,
    this.onBackToStandby,
    this.initialIp = '',
    this.initialPort = 8765,
    this.initialError,
  });

  final DeskClient client;
  final Future<void> Function(HostCredentials creds) onPaired;
  final VoidCallback? onBackToStandby;
  final String initialIp;
  final int initialPort;
  final String? initialError;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final LanDiscovery _discovery = LanDiscovery();
  late final TextEditingController _ipCtrl;
  late final TextEditingController _portCtrl;

  List<DiscoveredHost> _discovered = const [];
  String _pin = '';
  bool _scanning = false;
  bool _connecting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ipCtrl = TextEditingController(text: widget.initialIp);
    _portCtrl = TextEditingController(text: '${widget.initialPort}');
    _error = widget.initialError;
    _scanLan();
  }

  @override
  void dispose() {
    _ipCtrl.dispose();
    _portCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanLan() async {
    if (_scanning) return;
    setState(() {
      _scanning = true;
      _error = null;
    });
    final found = await _discovery.scan();
    if (!mounted) return;
    setState(() {
      _discovered = found;
      _scanning = false;
      if (found.isNotEmpty && _ipCtrl.text.trim().isEmpty) {
        _ipCtrl.text = found.first.ip;
        _portCtrl.text = '${found.first.port}';
      }
    });
  }

  Future<void> _connectAndPair() async {
    if (_connecting) return;
    final ip = _ipCtrl.text.trim();
    final port = int.tryParse(_portCtrl.text.trim()) ?? 8765;
    final pin = _pin.trim();

    if (ip.isEmpty) {
      setState(() => _error = 'Nhập hoặc chọn IP của máy tính Windows.');
      return;
    }
    if (pin.length != 6) {
      setState(() => _error = 'Nhập đủ 6 chữ số PIN hiển thị trên Windows Host.');
      return;
    }

    setState(() {
      _connecting = true;
      _error = null;
    });

    try {
      final creds = await widget.client.pair(ip: ip, port: port, pin: pin);
      await widget.onPaired(creds);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _connecting = false;
      });
    }
  }

  Widget _buildLeftPanel() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (widget.onBackToStandby != null) ...[
                IconButton(
                  tooltip: 'Quay lại Đồng hồ',
                  onPressed: widget.onBackToStandby,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 4),
              ],
              const Icon(Icons.grid_view_rounded, color: AppColors.accentBlue),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Kết nối Windows Host',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _scanning ? null : _scanLan,
                icon: _scanning
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.radar_rounded, size: 17),
                label: Text(_scanning ? 'Đang quét' : 'Quét LAN'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.bgSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: _discovered.isEmpty
                ? const Text(
                    'Chưa thấy host tự động — nhập IP hoặc bấm Quét LAN.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  )
                : Column(
                    children: _discovered
                        .map(
                          (host) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.desktop_windows_rounded,
                              color: AppColors.accentGreen,
                              size: 20,
                            ),
                            title: Text(host.name, style: const TextStyle(fontSize: 13)),
                            subtitle: Text(
                              '${host.ip}:${host.port}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            trailing: const Text(
                              'Chọn',
                              style: TextStyle(color: AppColors.accentBlue, fontSize: 12),
                            ),
                            onTap: () {
                              _ipCtrl.text = host.ip;
                              _portCtrl.text = '${host.port}';
                            },
                          ),
                        )
                        .toList(),
                  ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _ipCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Host IP',
                    hintText: '192.168.1.10',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: TextField(
                  controller: _portCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Port',
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF2B1418),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accentRed),
              ),
              child: Text(
                _error!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _connecting ? null : _connectAndPair,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 11),
              backgroundColor: AppColors.accentBlue,
              foregroundColor: AppColors.bgBase,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: _connecting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.bgBase,
                    ),
                  )
                : const Icon(Icons.link_rounded, size: 18),
            label: Text(
              _connecting ? 'Đang kết nối...' : 'Kết nối & Ghép đôi',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPinPanel() {
    return PinPadWidget(
      pin: _pin,
      enabled: !_connecting,
      onChanged: (next) => setState(() {
        _pin = next;
        _error = null;
      }),
      onCompleted: () {
        if (_ipCtrl.text.trim().isNotEmpty) {
          _connectAndPair();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 6, child: _buildLeftPanel()),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 5,
                      child: SingleChildScrollView(child: _buildPinPanel()),
                    ),
                  ],
                )
              : SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildLeftPanel(),
                      const SizedBox(height: 12),
                      _buildPinPanel(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
