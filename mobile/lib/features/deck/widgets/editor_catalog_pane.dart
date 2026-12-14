import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/deck/widgets/deck_tile.dart';
import 'package:deskdeck_mobile/features/deck/widgets/editor_presets.dart';
export 'package:deskdeck_mobile/features/deck/widgets/editor_slider_tabs.dart';

class EditorActionTab extends StatefulWidget {
  const EditorActionTab({
    super.key,
    required this.presets,
    required this.currentItem,
    required this.onSelectPreset,
  });

  final List<PresetEntry> presets;
  final DeckButton currentItem;
  final ValueChanged<PresetEntry> onSelectPreset;

  @override
  State<EditorActionTab> createState() => _EditorActionTabState();
}

class _EditorActionTabState extends State<EditorActionTab> {
  static const List<String> _categories = [
    'Tất cả',
    'Audio',
    'Media',
    'Apps',
    'Web',
    'System',
  ];

  String _selectedCat = 'Tất cả';

  @override
  Widget build(BuildContext context) {
    final source = widget.presets.isNotEmpty ? widget.presets : kDefaultPresets;
    final filtered = _selectedCat == 'Tất cả'
        ? source
        : source.where((p) => p.category == _selectedCat).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final cat = _categories[i];
              return ChoiceChip(
                label: Text(cat, style: const TextStyle(fontSize: 12)),
                selected: _selectedCat == cat,
                onSelected: (_) => setState(() => _selectedCat = cat),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisExtent: 48,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: filtered.length,
            itemBuilder: (_, i) {
              final preset = filtered[i];
              final active = widget.currentItem.action == preset.action &&
                  (widget.currentItem.target ?? '') == (preset.target ?? '') &&
                  widget.currentItem.label == preset.label;
              final pColor = parseHexColor(preset.colorHex);
              return InkWell(
                onTap: () => widget.onSelectPreset(preset),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: active ? pColor.withAlpha(36) : AppColors.bgSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: active ? pColor : AppColors.border,
                      width: active ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        DeckTile.resolveIcon(preset.icon),
                        size: 18,
                        color: pColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          preset.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class EditorIconTab extends StatelessWidget {
  const EditorIconTab({
    super.key,
    required this.client,
    required this.currentItem,
    required this.onUpdate,
  });

  final DeskClient client;
  final DeckButton currentItem;
  final ValueChanged<DeckButton> onUpdate;

  @override
  Widget build(BuildContext context) {
    final stickers = client.hostIcons.value;
    final accent = parseHexColor(currentItem.colorHex);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ChoiceChip(
              label: const Text('Material Icons'),
              selected: currentItem.iconType == 'material',
              onSelected: (_) => onUpdate(currentItem.copyWith(
                  iconType: 'material', icon: 'apps')),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('Stickers (${stickers.length})'),
              selected: currentItem.iconType == 'host_asset',
              onSelected: stickers.isEmpty
                  ? null
                  : (_) => onUpdate(currentItem.copyWith(
                        iconType: 'host_asset',
                        icon: stickers.first,
                      )),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: currentItem.iconType == 'host_asset'
              ? GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: stickers.length,
                  itemBuilder: (_, i) {
                    final name = stickers[i];
                    final selected = currentItem.icon == name;
                    return InkWell(
                      onTap: () => onUpdate(currentItem.copyWith(icon: name)),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.bgSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? accent : AppColors.border,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Image(
                          image: ResizeImage(
                            NetworkImage(
                              client.iconUrl(name),
                              headers: client.authHeaders,
                            ),
                            width: 64,
                          ),
                        ),
                      ),
                    );
                  },
                )
              : GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: kMaterialIconNames.length,
                  itemBuilder: (_, i) {
                    final name = kMaterialIconNames[i];
                    final selected = currentItem.icon == name;
                    return InkWell(
                      onTap: () => onUpdate(currentItem.copyWith(icon: name)),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected
                              ? accent.withAlpha(32)
                              : AppColors.bgSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? accent : AppColors.border,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Icon(
                          DeckTile.resolveIcon(name),
                          color: selected ? accent : AppColors.textPrimary,
                          size: 24,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class EditorColorTab extends StatelessWidget {
  const EditorColorTab({
    super.key,
    required this.currentHex,
    required this.onSelectHex,
  });

  final String currentHex;
  final ValueChanged<String> onSelectHex;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      itemCount: kEditorColorSwatches.length,
      itemBuilder: (_, i) {
        final hex = kEditorColorSwatches[i];
        final c = parseHexColor(hex);
        final active = currentHex.toUpperCase() == hex;
        return InkWell(
          onTap: () => onSelectHex(hex),
          customBorder: const CircleBorder(),
          child: Container(
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(
                color: active ? Colors.white : const Color(0x44FFFFFF),
                width: active ? 3 : 1,
              ),
            ),
            child: active
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 22)
                : null,
          ),
        );
      },
    );
  }
}
