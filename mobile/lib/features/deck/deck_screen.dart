import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/features/deck/grid_layout_engine.dart';
import 'package:deskdeck_mobile/features/deck/widgets/deck_background.dart';
import 'package:deskdeck_mobile/features/deck/widgets/deck_edit_overlay.dart';
import 'package:deskdeck_mobile/features/deck/widgets/item_editor_sheet.dart';
import 'package:deskdeck_mobile/features/deck/widgets/slider_magnifier_overlay.dart';

class DeckScreen extends StatefulWidget {
  const DeckScreen({
    super.key,
    required this.client,
    required this.gridScale,
    this.deckBackground = DeckBackgroundStyle.bingDaily,
    this.bingImageUrl,
    this.useSharedBackground = false,
    this.compact = false,
    this.tileSurfaceColor,
    this.onWakeFullDeck,
    this.onEditModeChanged,
  });

  final DeskClient client;
  final GridScale gridScale;
  final DeckBackgroundStyle deckBackground;
  final String? bingImageUrl;
  final bool useSharedBackground;
  final bool compact;
  final Color? tileSurfaceColor;
  final VoidCallback? onWakeFullDeck;
  final ValueChanged<bool>? onEditModeChanged;

  @override
  State<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends State<DeckScreen> {
  bool _editMode = false;
  bool _saving = false;
  int _pageRowOffset = 0;
  List<DeckButton> _draftItems = [];

  String? _draggingId;
  List<DeckButton>? _dragBaseItems;
  Offset _dragStartGlobal = Offset.zero;
  Offset _dragStartTopLeft = Offset.zero;
  Offset _dragTopLeft = Offset.zero;
  int _hoverCol = 0;
  int _hoverRow = 0;
  bool _hoverValid = true;

  void _setEditMode(bool value) {
    if (_editMode == value) return;
    setState(() {
      _editMode = value;
      if (!value) _clearDragState();
    });
    widget.onEditModeChanged?.call(value);
  }

  void _clearDragState() {
    _draggingId = null;
    _dragBaseItems = null;
    _hoverValid = true;
  }

  void _enterEditMode(int cols, int rows) {
    HapticFeedback.mediumImpact();
    final raw = widget.client.deckSnapshot.value?.buttons ?? const [];
    setState(() {
      _draftItems = resolveGridLayout(raw, cols, rows).placed;
      _editMode = true;
      _clearDragState();
    });
    widget.onEditModeChanged?.call(true);
  }

  Future<void> _exitAndSaveEditMode() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.client.saveButtons(_draftItems);
      if (!mounted) return;
      setState(() {
        _editMode = false;
        _saving = false;
        _clearDragState();
      });
      widget.onEditModeChanged?.call(false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi lưu bố cục: $e')),
      );
    }
  }

  Future<void> _editOrAddAt({
    required int col,
    required int row,
    required int cols,
    required int rows,
    DeckButton? existing,
  }) async {
    final res = await showItemEditorSheet(
      context: context,
      client: widget.client,
      col: col,
      row: row,
      maxCols: cols,
      maxRows: rows,
      existing: existing,
    );
    if (res == null || !mounted) return;

    if (res.deleted && existing != null) {
      setState(() => _draftItems.removeWhere((b) => b.id == existing.id));
      return;
    }

    final edited = res.item;
    if (edited == null) return;

    final result = reflowWithPinnedItem(_draftItems, edited, cols, rows);
    if (result.displaced.isNotEmpty) {
      final confirmed = await confirmDeckDisplacement(context, result.displaced);
      if (!confirmed || !mounted) return;
    }

    setState(() => _draftItems = result.placed);
  }

  void _onTilePanStart(
    DeckButton item,
    Offset globalPosition,
    double cellW,
    double cellH,
    double gap,
    int rowOffset,
  ) {
    HapticFeedback.selectionClick();
    final origin = Offset(
        item.col * (cellW + gap), (item.row - rowOffset) * (cellH + gap));
    setState(() {
      _dragBaseItems = List.of(_draftItems);
      _draggingId = item.id;
      _dragStartGlobal = globalPosition;
      _dragStartTopLeft = origin;
      _dragTopLeft = origin;
      _hoverCol = item.col;
      _hoverRow = item.row;
      _hoverValid = true;
    });
  }

  void _onTilePanUpdate({
    required DeckButton item,
    required Offset globalPosition,
    required int cols,
    required int rows,
    required double cellW,
    required double cellH,
    required double gap,
    required double maxW,
    required double maxH,
    required int rowOffset,
  }) {
    final base = _dragBaseItems;
    if (base == null || _draggingId != item.id) return;

    final cSpan = (item.isSlider ? item.colSpan : 1).clamp(1, cols);
    final rSpan = (item.isSlider ? item.rowSpan : 1).clamp(1, rows);
    final w = cellW * cSpan + gap * (cSpan - 1);
    final h = cellH * rSpan + gap * (rSpan - 1);

    final delta = globalPosition - _dragStartGlobal;
    final nextDx = (_dragStartTopLeft.dx + delta.dx).clamp(-gap, maxW - w + gap);
    final nextDy = (_dragStartTopLeft.dy + delta.dy).clamp(-gap, maxH - h + gap);
    final nextCol = (nextDx / (cellW + gap)).round().clamp(0, cols - cSpan);
    final nextRow =
        ((nextDy / (cellH + gap)).round() + rowOffset).clamp(0, rows - rSpan);

    setState(() {
      _dragTopLeft = Offset(nextDx, nextDy);
      if (nextCol != _hoverCol || nextRow != _hoverRow) {
        _hoverCol = nextCol;
        _hoverRow = nextRow;
        final res = liveReflowForDrag(base, item.id, nextCol, nextRow, cols, rows);
        _hoverValid = res.displaced.isEmpty;
        if (_hoverValid) {
          HapticFeedback.selectionClick();
          _draftItems = res.placed;
        }
      }
    });
  }

  void _onTilePanEnd() {
    if (_draggingId == null) return;
    setState(_clearDragState);
  }

  String? _resolveIconUrl(DeckButton btn) {
    if (btn.iconType == 'host_asset') return widget.client.iconUrl(btn.icon);
    if (btn.iconType == 'url') return btn.icon;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final (cols, rows) = gridDimensionsForScale(widget.gridScale, isLandscape);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (!widget.useSharedBackground)
          DeckBackgroundLayer(
            style: widget.deckBackground,
            bingImageUrl: widget.bingImageUrl,
          ),
        SafeArea(
          child: ValueListenableBuilder<DeckSnapshot?>(
            valueListenable: widget.client.deckSnapshot,
            builder: (context, snapshot, _) {
              if (snapshot == null && !_editMode) {
                return const Center(child: CircularProgressIndicator());
              }
              final items = (_editMode
                  ? List<DeckButton>.from(_draftItems)
                  : resolveGridLayout(
                      snapshot?.buttons ?? const [],
                      cols,
                      rows,
                    ).placed)
                ..sort((a, b) => a.id.compareTo(b.id));

              DeckButton? draggedItem;
              if (_draggingId != null) {
                for (final b in items) {
                  if (b.id == _draggingId) {
                    draggedItem = b;
                    break;
                  }
                }
              }

              return Column(
                children: [
                  if (_editMode)
                    buildDeckEditToolbar(
                      saving: _saving,
                      onSave: _exitAndSaveEditMode,
                      onCancel: () => _setEditMode(false),
                    ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onLongPress: (_editMode || widget.compact)
                          ? null
                          : () => _enterEditMode(cols, rows),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          widget.compact ? 8 : 16,
                          widget.compact ? 18 : (_editMode ? 4 : 26),
                          widget.compact ? 10 : 16,
                          widget.compact ? 10 : 14,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final paged = !widget.compact && rows > 3;
                                  final vRows = paged ? 3 : rows;
                                  final maxOff = paged ? rows - vRows : 0;
                                  final rowOff = paged
                                      ? _pageRowOffset.clamp(0, maxOff)
                                      : 0;
                                  final gap = widget.compact ? 6.0 : 10.0;
                                  final cellW =
                                      (constraints.maxWidth - gap * (cols - 1)) /
                                          cols;
                                  final cellH = (constraints.maxHeight -
                                          gap * (vRows - 1)) /
                                      vRows;
                                  final visibleItems = paged
                                      ? items
                                          .where((it) =>
                                              it.row < rowOff + vRows &&
                                              it.row +
                                                      (it.isSlider
                                                          ? it.rowSpan
                                                          : 1) >
                                                  rowOff)
                                          .toList()
                                      : items;

                                  return Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      if (_editMode)
                                        ...buildDeckEmptySlots(
                                          cols: cols,
                                          rows: rows,
                                          cellW: cellW,
                                          cellH: cellH,
                                          gap: gap,
                                          items: items,
                                          rowOffset: rowOff,
                                          visibleRows: vRows,
                                          onAddAt: (c, r) => _editOrAddAt(
                                            col: c,
                                            row: r,
                                            cols: cols,
                                            rows: rows,
                                          ),
                                        ),
                                      if (_editMode && draggedItem != null)
                                        buildDeckDragGhost(
                                          item: draggedItem,
                                          cols: cols,
                                          rows: rows,
                                          cellW: cellW,
                                          cellH: cellH,
                                          gap: gap,
                                          hoverCol: _hoverCol,
                                          hoverRow: _hoverRow,
                                          valid: _hoverValid,
                                          rowOffset: rowOff,
                                        ),
                                      ...visibleItems.map(
                                        (item) => _buildPlacedItem(
                                          item: item,
                                          cols: cols,
                                          rows: rows,
                                          rowOffset: rowOff,
                                          cellW: cellW,
                                          cellH: cellH,
                                          gap: gap,
                                          maxW: constraints.maxWidth,
                                          maxH: constraints.maxHeight,
                                        ),
                                      ),
                                      if (draggedItem != null)
                                        buildDeckFloatingOverlay(
                                          item: draggedItem,
                                          client: widget.client,
                                          editMode: _editMode,
                                          cols: cols,
                                          rows: rows,
                                          cellW: cellW,
                                          cellH: cellH,
                                          gap: gap,
                                          dragTopLeft: _dragTopLeft,
                                          surfaceColor: widget.tileSurfaceColor,
                                          iconImageUrl:
                                              _resolveIconUrl(draggedItem),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            if (!widget.compact && rows > 3)
                              buildDeckPagingRail(
                                currentPage: _pageRowOffset > 0 ? 1 : 0,
                                totalPages: 2,
                                surfaceColor: widget.tileSurfaceColor,
                                onPrev: _pageRowOffset > 0
                                    ? () => setState(() => _pageRowOffset = 0)
                                    : null,
                                onNext: _pageRowOffset < rows - 3
                                    ? () => setState(
                                        () => _pageRowOffset = rows - 3)
                                    : null,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPlacedItem({
    required DeckButton item,
    required int cols,
    required int rows,
    required int rowOffset,
    required double cellW,
    required double cellH,
    required double gap,
    required double maxW,
    required double maxH,
  }) {
    final cSpan = (item.isSlider ? item.colSpan : 1).clamp(1, cols);
    final rSpan = (item.isSlider ? item.rowSpan : 1).clamp(1, rows);
    final w = cellW * cSpan + gap * (cSpan - 1);
    final h = cellH * rSpan + gap * (rSpan - 1);
    final isDragging = _draggingId == item.id;

    final contentTile = buildDeckTileContent(
      item: item,
      client: widget.client,
      editMode: _editMode,
      compact: widget.compact,
      surfaceColor: widget.tileSurfaceColor,
      iconImageUrl: _resolveIconUrl(item),
      onTapNormal: () => widget.client.triggerButton(item.id),
      onTapEdit: () => _editOrAddAt(
        col: item.col,
        row: item.row,
        cols: cols,
        rows: rows,
        existing: item,
      ),
      onLongPress: (_editMode || widget.compact)
          ? null
          : () => _enterEditMode(cols, rows),
      onDelete: () =>
          setState(() => _draftItems.removeWhere((b) => b.id == item.id)),
      onTapMagnify: widget.compact
          ? (rect) => showSliderMagnifierOverlay(
                context: context,
                item: item,
                client: widget.client,
                anchorRect: rect,
              )
          : null,
    );

    Widget placedChild = contentTile;
    if (_editMode) {
      placedChild = GestureDetector(
        behavior: HitTestBehavior.translucent,
        dragStartBehavior: DragStartBehavior.down,
        onPanStart: (d) =>
            _onTilePanStart(item, d.globalPosition, cellW, cellH, gap, rowOffset),
        onPanUpdate: (d) => _onTilePanUpdate(
          item: item,
          globalPosition: d.globalPosition,
          cols: cols,
          rows: rows,
          cellW: cellW,
          cellH: cellH,
          gap: gap,
          maxW: maxW,
          maxH: maxH,
          rowOffset: rowOffset,
        ),
        onPanEnd: (_) => _onTilePanEnd(),
        onPanCancel: _onTilePanEnd,
        child: Opacity(
          opacity: isDragging ? 0.0 : 1.0,
          child: contentTile,
        ),
      );
    }

    return AnimatedPositioned(
      key: ValueKey('pos_${item.id}'),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      left: item.col * (cellW + gap),
      top: (item.row - rowOffset) * (cellH + gap),
      width: w,
      height: h,
      child: placedChild,
    );
  }
}
