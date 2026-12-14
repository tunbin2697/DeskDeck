import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

Future<void> showButtonEditorSheet({
  required BuildContext context,
  required DeskClient client,
  String? initialButtonId,
}) async {
  await client.fetchCatalog();
  if (!context.mounted) return;

  final snapshot = client.deckSnapshot.value;
  final working = List<DeckButton>.from(snapshot?.buttons ?? const []);

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.bgSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: AppColors.border),
    ),
    builder: (ctx) => _DeckEditorBody(
      client: client,
      initialButtons: working,
      initialSelectedId: initialButtonId,
    ),
  );
}

class _DeckEditorBody extends StatefulWidget {
  const _DeckEditorBody({
    required this.client,
    required this.initialButtons,
    this.initialSelectedId,
  });

  final DeskClient client;
  final List<DeckButton> initialButtons;
  final String? initialSelectedId;

  @override
  State<_DeckEditorBody> createState() => _DeckEditorBodyState();
}

class _DeckEditorBodyState extends State<_DeckEditorBody> {
  static const List<String> _colors = [
    '#3B82F6',
    '#10B981',
    '#F59E0B',
    '#EF4444',
    '#8B5CF6',
    '#06B6D4',
    '#EC4899',
    '#14B8A6',
  ];

  static const List<String> _materialIcons = [
    'apps',
    'public',
    'terminal',
    'folder',
    'edit_note',
    'calculate',
    'volume_up',
    'volume_down',
    'volume_off',
    'play_arrow',
    'skip_next',
    'skip_previous',
    'speed',
    'music_note',
    'code',
    'lock',
    'screenshot',
  ];

  late List<DeckButton> _buttons;
  int _selectedIdx = 0;
  bool _saving = false;
  String? _error;

  late final TextEditingController _labelCtrl;
  late final TextEditingController _targetCtrl;
  late final TextEditingController _urlIconCtrl;

  @override
  void initState() {
    super.initState();
    _buttons = List<DeckButton>.from(widget.initialButtons);
    if (_buttons.isEmpty) {
      _buttons.add(
        const DeckButton(
          id: 'btn_1',
          label: 'Google',
          icon: 'public',
          colorHex: '#3B82F6',
          action: 'open_url',
          target: 'https://www.google.com',
        ),
      );
    }
    if (widget.initialSelectedId != null) {
      final found = _buttons.indexWhere((b) => b.id == widget.initialSelectedId);
      if (found >= 0) _selectedIdx = found;
    }
    _labelCtrl = TextEditingController();
    _targetCtrl = TextEditingController();
    _urlIconCtrl = TextEditingController();
    _syncControllers();
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _targetCtrl.dispose();
    _urlIconCtrl.dispose();
    super.dispose();
  }

  void _syncControllers() {
    final btn = _buttons[_selectedIdx];
    _labelCtrl.text = btn.label;
    _targetCtrl.text = btn.target ?? '';
    _urlIconCtrl.text = btn.iconType == 'url' ? btn.icon : '';
  }

  void _updateSelected(DeckButton next) {
    setState(() {
      _buttons[_selectedIdx] = next;
      _error = null;
    });
  }

  void _addNewButton() {
    final id = 'custom_${DateTime.now().millisecondsSinceEpoch % 100000}';
    setState(() {
      _buttons.add(
        DeckButton(
          id: id,
          label: 'Web mới',
          icon: 'public',
          iconType: 'material',
          colorHex: '#14B8A6',
          action: 'open_url',
          target: 'https://www.google.com',
        ),
      );
      _selectedIdx = _buttons.length - 1;
      _syncControllers();
    });
  }

  void _deleteSelected() {
    if (_buttons.length <= 1) return;
    setState(() {
      _buttons.removeAt(_selectedIdx);
      _selectedIdx = _selectedIdx.clamp(0, _buttons.length - 1);
      _syncControllers();
    });
  }

  Future<void> _saveAll() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.client.saveButtons(_buttons);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final btn = _buttons[_selectedIdx];
    final actions = widget.client.catalogActions.value;
    final stickers = widget.client.hostIcons.value;
    final selectedCatalog = actions.cast<ActionCatalogEntry?>().firstWhere(
          (a) => a?.action == btn.action,
          orElse: () => null,
        );
    final needsTarget = selectedCatalog?.needsTarget ??
        (btn.action == 'open_url' || btn.action == 'launch_app');

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              Row(
                children: [
                  const Text(
                    'Tùy chỉnh nút Deck & Developer API',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: _addNewButton,
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Thêm nút'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _saving ? null : _saveAll,
                    icon: const Icon(Icons.save_rounded, size: 17),
                    label: Text(_saving ? 'Đang lưu...' : 'Lưu lên PC'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _buttons.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final item = _buttons[idx];
                    return ChoiceChip(
                      label: Text(item.label),
                      selected: idx == _selectedIdx,
                      onSelected: (_) {
                        setState(() {
                          _selectedIdx = idx;
                          _syncControllers();
                        });
                      },
                    );
                  },
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.accentRed, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _labelCtrl,
                              decoration: const InputDecoration(labelText: 'Tên nút'),
                              onChanged: (v) => _updateSelected(btn.copyWith(label: v)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: actions.any((a) => a.action == btn.action)
                                  ? btn.action
                                  : null,
                              decoration: const InputDecoration(labelText: 'Hành động Windows'),
                              items: actions
                                  .map((a) => DropdownMenuItem(
                                        value: a.action,
                                        child: Text(a.label, overflow: TextOverflow.ellipsis),
                                      ))
                                  .toList(),
                              onChanged: (val) {
                                if (val == null) return;
                                _updateSelected(btn.copyWith(action: val));
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Xóa nút này',
                            onPressed: _buttons.length > 1 ? _deleteSelected : null,
                            icon: const Icon(Icons.delete_outline_rounded,
                                color: AppColors.accentRed),
                          ),
                        ],
                      ),
                      if (needsTarget) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _targetCtrl,
                          decoration: InputDecoration(
                            labelText: btn.action == 'open_url'
                                ? 'URL trang web (https://...)'
                                : 'Tên EXE hoặc đường dẫn app',
                            hintText: selectedCatalog?.targetHint ?? '',
                          ),
                          onChanged: (v) => _updateSelected(btn.copyWith(target: v)),
                        ),
                      ],
                      const SizedBox(height: 10),
                      const Text('Màu nhấn',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: _colors.map((hex) {
                          final c = parseHexColor(hex);
                          final active = btn.colorHex.toUpperCase() == hex;
                          return GestureDetector(
                            onTap: () => _updateSelected(btn.copyWith(colorHex: hex)),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: active ? Colors.white : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Text('Kiểu Icon:',
                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Material'),
                            selected: btn.iconType == 'material',
                            onSelected: (_) => _updateSelected(
                                btn.copyWith(iconType: 'material', icon: 'apps')),
                          ),
                          const SizedBox(width: 6),
                          ChoiceChip(
                            label: Text('Stickers (${stickers.length})'),
                            selected: btn.iconType == 'host_asset',
                            onSelected: stickers.isEmpty
                                ? null
                                : (_) => _updateSelected(btn.copyWith(
                                      iconType: 'host_asset',
                                      icon: stickers.first,
                                    )),
                          ),
                          const SizedBox(width: 6),
                          ChoiceChip(
                            label: const Text('URL ảnh mạng'),
                            selected: btn.iconType == 'url',
                            onSelected: (_) => _updateSelected(
                                btn.copyWith(iconType: 'url', icon: _urlIconCtrl.text)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (btn.iconType == 'material')
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _materialIcons
                              .map((ic) => ChoiceChip(
                                    label: Text(ic, style: const TextStyle(fontSize: 11)),
                                    selected: btn.icon == ic,
                                    onSelected: (_) =>
                                        _updateSelected(btn.copyWith(icon: ic)),
                                  ))
                              .toList(),
                        )
                      else if (btn.iconType == 'host_asset')
                        SizedBox(
                          height: 130,
                          child: GridView.builder(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 8,
                              mainAxisSpacing: 6,
                              crossAxisSpacing: 6,
                            ),
                            itemCount: stickers.length,
                            itemBuilder: (_, i) {
                              final name = stickers[i];
                              final selected = btn.icon == name;
                              return InkWell(
                                onTap: () => _updateSelected(btn.copyWith(icon: name)),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: AppColors.bgElevated,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.accentBlue
                                          : AppColors.border,
                                      width: selected ? 2 : 1,
                                    ),
                                  ),
                                  child: Image(
                                    image: ResizeImage(
                                      NetworkImage(
                                        widget.client.iconUrl(name),
                                        headers: widget.client.authHeaders,
                                      ),
                                      width: 64,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        )
                      else
                        TextField(
                          controller: _urlIconCtrl,
                          decoration: const InputDecoration(
                            labelText: 'URL ảnh icon (https://...)',
                            hintText: 'https://cdn-icons-png.flaticon.com/...',
                          ),
                          onChanged: (v) => _updateSelected(btn.copyWith(icon: v)),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
