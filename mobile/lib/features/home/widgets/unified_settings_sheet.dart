import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/home/widgets/settings_tabs.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';

Future<void> showUnifiedSettingsSheet({
  required BuildContext context,
  required StandbyPreferences initialStandby,
  required DeviceSettings initialDevice,
  required bool isHostConnected,
  required bool hasSavedHost,
  required ValueChanged<StandbyPreferences> onStandbyChanged,
  required ValueChanged<DeviceSettings> onDeviceChanged,
  required VoidCallback onRefreshWeatherAndPhotos,
  VoidCallback? onCycleBackdrop,
  VoidCallback? onOpenConnect,
  VoidCallback? onRetrySavedHost,
  VoidCallback? onOpenEditor,
  VoidCallback? onRefreshDeck,
  IdleThemeSpec? idleTheme,
  Future<void> Function()? onRefreshIdleTheme,
  VoidCallback? onDisconnect,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _SettingsScreen(
        initialStandby: initialStandby,
        initialDevice: initialDevice,
        isHostConnected: isHostConnected,
        onStandbyChanged: onStandbyChanged,
        onDeviceChanged: onDeviceChanged,
        onRefreshWeatherAndPhotos: onRefreshWeatherAndPhotos,
        onCycleBackdrop: onCycleBackdrop,
        onRefreshDeck: onRefreshDeck,
        idleTheme: idleTheme,
        onRefreshIdleTheme: onRefreshIdleTheme,
      ),
    ),
  );
}

class _SettingsScreen extends StatefulWidget {
  const _SettingsScreen({
    required this.initialStandby,
    required this.initialDevice,
    required this.isHostConnected,
    required this.onStandbyChanged,
    required this.onDeviceChanged,
    required this.onRefreshWeatherAndPhotos,
    this.onCycleBackdrop,
    this.onRefreshDeck,
    this.idleTheme,
    this.onRefreshIdleTheme,
  });

  final StandbyPreferences initialStandby;
  final DeviceSettings initialDevice;
  final bool isHostConnected;
  final ValueChanged<StandbyPreferences> onStandbyChanged;
  final ValueChanged<DeviceSettings> onDeviceChanged;
  final VoidCallback onRefreshWeatherAndPhotos;
  final VoidCallback? onCycleBackdrop;
  final VoidCallback? onRefreshDeck;
  final IdleThemeSpec? idleTheme;
  final Future<void> Function()? onRefreshIdleTheme;

  @override
  State<_SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<_SettingsScreen> {
  late StandbyPreferences _standby;
  late DeviceSettings _device;
  int _section = 0;

  @override
  void initState() {
    super.initState();
    _standby = widget.initialStandby;
    _device = widget.initialDevice;
  }

  void _updateStandby(StandbyPreferences next) {
    setState(() => _standby = next);
    widget.onStandbyChanged(next);
  }

  void _updateDevice(DeviceSettings next) {
    setState(() => _device = next);
    widget.onDeviceChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgBase,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // LEFT RAIL (30%): Categories & Close button
              Expanded(
                flex: 30,
                child: _buildLeftRail(context),
              ),
              const SizedBox(width: 12),
              // RIGHT PANEL (70%): Scrollable Settings Cards
              Expanded(
                flex: 70,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E131D),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SingleChildScrollView(
                    child: _buildActivePanel(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeftRail(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.settings_rounded, size: 18, color: AppColors.accentBlue),
              SizedBox(width: 8),
              Text(
                'CÀI ĐẶT',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _NavTile(
                    label: 'Giao diện Deck',
                    icon: Icons.grid_view_rounded,
                    selected: _section == 0,
                    onTap: () => setState(() => _section = 0),
                  ),
                  const SizedBox(height: 6),
                  _NavTile(
                    label: 'Đồng hồ & Hiệu ứng',
                    icon: Icons.schedule_rounded,
                    selected: _section == 1,
                    onTap: () => setState(() => _section = 1),
                  ),
                  const SizedBox(height: 6),
                  _NavTile(
                    label: 'Đồng bộ dữ liệu',
                    icon: Icons.sync_rounded,
                    selected: _section == 2,
                    onTap: () => setState(() => _section = 2),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.close_rounded, size: 17),
            label: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Widget _buildActivePanel() {
    switch (_section) {
      case 0:
        return DeckSettingsPanel(
          standby: _standby,
          device: _device,
          onStandbyChanged: _updateStandby,
          onDeviceChanged: _updateDevice,
        );
      case 1:
        return ClockSettingsPanel(
          standby: _standby,
          onStandbyChanged: _updateStandby,
          onCycleBackdrop: widget.onCycleBackdrop,
        );
      default:
        return SyncSettingsPanel(
          isHostConnected: widget.isHostConnected,
          onRefreshWeatherAndPhotos: widget.onRefreshWeatherAndPhotos,
          onRefreshDeck: widget.onRefreshDeck,
          idleTheme: widget.idleTheme,
          onRefreshIdleTheme: widget.onRefreshIdleTheme,
        );
    }
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color:
              selected ? AppColors.accentBlue.withAlpha(36) : AppColors.bgBase,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.accentBlue : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? AppColors.accentBlue : AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color:
                      selected ? AppColors.accentBlue : AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
