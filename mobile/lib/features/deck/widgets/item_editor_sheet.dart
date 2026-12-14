import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/deck/widgets/deck_tile.dart';
import 'package:deskdeck_mobile/features/deck/widgets/editor_catalog_pane.dart';
import 'package:deskdeck_mobile/features/deck/widgets/editor_presets.dart';

class ItemEditResult {
  const ItemEditResult({this.item, this.deleted = false});

  final DeckButton? item;
  final bool deleted;
}

Future<ItemEditResult?> showItemEditorSheet({
  required BuildContext context,
  required DeskClient client,
  required int col,
  required int row,
  required int maxCols,
  required int maxRows,
  DeckButton? existing,
}) async {
  // Fetch catalog/mixer in background or quickly without blocking UI open
  if (client.catalogPresets.value.isEmpty) {
    client.fetchCatalog();
  }
  client.fetchMixer();

  return Navigator.of(context).push<ItemEditResult>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _MasterDetailEditorScreen(
        client: client,
        col: col,
        row: row,
        maxCols: maxCols,
        maxRows: maxRows,
        existing: existing,
      ),
    ),
  );
}

class _MasterDetailEditorScreen extends StatefulWidget {
  const _MasterDetailEditorScreen({
    required this.client,
    required this.col,
    required this.row,
    required this.maxCols,
    required this.maxRows,
    this.existing,
  });

  final DeskClient client;
  final int col;
  final int row;
  final int maxCols;
  final int maxRows;
  final DeckButton? existing;

  @override
  State<_MasterDetailEditorScreen> createState() =>
      _MasterDetailEditorScreenState();
}

class _MasterDetailEditorScreenState extends State<_MasterDetailEditorScreen> {
  late DeckButton _item;
  int _rightTab = 0;

  @override
  void initState() {
    super.initState();
    _rightTab = widget.existing != null ? 1 : 0;
    final presets = widget.client.catalogPresets.value.isNotEmpty
        ? widget.client.catalogPresets.value
        : kDefaultPresets;
    final first = presets.first;

    _item = widget.existing ??
        DeckButton(
          id: 'item_${DateTime.now().millisecondsSinceEpoch % 1000000}',
          label: first.label,
          icon: first.icon,
          iconType: 'material',
          colorHex: first.colorHex,
          action: first.action,
          target: first.target ?? '',
          kind: 'button',
          col: widget.col,
          row: widget.row,
          colSpan: 1,
          rowSpan: 1,
        );
  }

  void _update(DeckButton next) => setState(() => _item = next);

  void _applyPreset(PresetEntry preset) {
    _update(_item.copyWith(
      kind: 'button',
      colSpan: 1,
      rowSpan: 1,
      label: preset.label,
      action: preset.action,
      target: preset.target ?? '',
      icon: _item.iconType == 'host_asset' ? _item.icon : preset.icon,
      colorHex: preset.colorHex,
    ));
  }

  String? _previewIconUrl() {
    if (_item.iconType == 'host_asset') return widget.client.iconUrl(_item.icon);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;

    return Scaffold(
      backgroundColor: AppColors.bgBase,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // LEFT COLUMN (38%): Live Preview & Thumb-Zone Actions
              Expanded(
                flex: 38,
                child: _buildLeftPreviewPane(isNew),
              ),
              const SizedBox(width: 12),
              // RIGHT COLUMN (62%): 3-Tab Customization Panel
              Expanded(
                flex: 62,
                child: _buildRightTabPane(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeftPreviewPane(bool isNew) {
    final accent = parseHexColor(_item.colorHex);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _modeButton(
                        label: 'Nút 1×1',
                        selected: _item.kind == 'button',
                        onTap: () {
                          setState(() => _rightTab = 0);
                          _update(_item.copyWith(
                            kind: 'button',
                            colSpan: 1,
                            rowSpan: 1,
                            action: _item.action == 'volume_set'
                                ? kDefaultPresets.first.action
                                : _item.action,
                            label: _item.action == 'volume_set'
                                ? kDefaultPresets.first.label
                                : _item.label,
                            target: _item.action == 'volume_set'
                                ? (kDefaultPresets.first.target ?? '')
                                : _item.target,
                          ));
                        },
                      ),
                      const SizedBox(width: 6),
                      _modeButton(
                        label: 'Thanh trượt',
                        selected: _item.kind == 'slider',
                        onTap: () {
                          setState(() => _rightTab = 0);
                          _update(_item.copyWith(
                            kind: 'slider',
                            colSpan: widget.maxCols >= 2 ? 2 : 1,
                            rowSpan: 1,
                            action: 'volume_set',
                            label: 'Âm lượng PC',
                            sliderKind: 'master_volume',
                          ));
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (!isNew)
                IconButton(
                  tooltip: 'Xóa ô này',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.pop(
                    context,
                    const ItemEditResult(deleted: true),
                  ),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.accentRed,
                    size: 20,
                  ),
                ),
            ],
          ),
          const Spacer(),
          if (_item.kind == 'slider')
            Container(
              width: _item.isVerticalSlider ? 92 : 185,
              height: _item.isVerticalSlider ? 132 : 76,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bgElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent, width: 1.5),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _item.isVerticalSlider
                        ? Icons.swap_vert_rounded
                        : Icons.swap_horiz_rounded,
                    color: accent,
                    size: 26,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_item.colSpan}×${_item.rowSpan}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              width: 108,
              height: 108,
              child: DeckTile(
                button: _item,
                iconImageUrl: _previewIconUrl(),
                authHeaders: widget.client.authHeaders,
                onTap: () {},
              ),
            ),
          const SizedBox(height: 10),
          Text(
            _item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const Text(
            'Tự động theo chức năng',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Hủy'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: () =>
                      Navigator.pop(context, ItemEditResult(item: _item)),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    backgroundColor: AppColors.accentBlue,
                    foregroundColor: AppColors.bgBase,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text(
                    'Lưu',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRightTabPane() {
    final isSlider = _item.kind == 'slider';
    final tabLabels = isSlider
        ? const ['1. Chức năng', '2. Kích cỡ', '3. Màu sắc']
        : const ['1. Action', '2. Icon', '3. Màu sắc'];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: List.generate(tabLabels.length, (i) {
              final active = _rightTab == i;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                  child: InkWell(
                    onTap: () => setState(() => _rightTab = i),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.accentBlue.withAlpha(38)
                            : AppColors.bgBase,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              active ? AppColors.accentBlue : AppColors.border,
                        ),
                      ),
                      child: Text(
                        tabLabels[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? AppColors.accentBlue
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _buildActiveTabBody(isSlider),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveTabBody(bool isSlider) {
    if (_rightTab == 2) {
      return EditorColorTab(
        currentHex: _item.colorHex,
        onSelectHex: (hex) => _update(_item.copyWith(colorHex: hex)),
      );
    }
    if (isSlider) {
      if (_rightTab == 0) {
        return ValueListenableBuilder<MixerState>(
          valueListenable: widget.client.mixerState,
          builder: (_, mixer, _) => EditorSliderSourceTab(
            mixer: mixer,
            currentItem: _item,
            onUpdate: _update,
          ),
        );
      }
      return EditorSliderSizeTab(
        currentItem: _item,
        maxCols: widget.maxCols,
        maxRows: widget.maxRows,
        onUpdate: _update,
      );
    }

    if (_rightTab == 0) {
      return ValueListenableBuilder<List<PresetEntry>>(
        valueListenable: widget.client.catalogPresets,
        builder: (_, presets, _) => EditorActionTab(
          presets: presets,
          currentItem: _item,
          onSelectPreset: _applyPreset,
        ),
      );
    }
    return ValueListenableBuilder<List<String>>(
      valueListenable: widget.client.hostIcons,
      builder: (_, _, _) => EditorIconTab(
        client: widget.client,
        currentItem: _item,
        onUpdate: _update,
      ),
    );
  }

  Widget _modeButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentBlue.withAlpha(38) : AppColors.bgBase,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.accentBlue : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.accentBlue : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
