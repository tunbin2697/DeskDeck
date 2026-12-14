import 'package:deskdeck_mobile/core/models/deck_models.dart';

class GridReflowResult {
  const GridReflowResult({
    required this.placed,
    this.displaced = const [],
  });

  final List<DeckButton> placed;
  final List<DeckButton> displaced;
}

(int colSpan, int rowSpan) _normalizedSpan(
  DeckButton item,
  int cols,
  int rows,
) {
  if (!item.isSlider) return (1, 1);
  final rSpan = item.rowSpan.clamp(1, rows);
  final cSpan = rSpan > 1 ? 1 : item.colSpan.clamp(1, cols);
  return (cSpan, rSpan);
}

bool _canPlace(
  List<List<bool>> occupied,
  int col,
  int row,
  int colSpan,
  int rowSpan,
  int cols,
  int rows,
) {
  if (row < 0 || col < 0 || col + colSpan > cols || row + rowSpan > rows) {
    return false;
  }
  for (var dr = 0; dr < rowSpan; dr++) {
    for (var dc = 0; dc < colSpan; dc++) {
      if (occupied[row + dr][col + dc]) return false;
    }
  }
  return true;
}

void _markOccupied(
  List<List<bool>> occupied,
  int col,
  int row,
  int colSpan,
  int rowSpan,
) {
  for (var dr = 0; dr < rowSpan; dr++) {
    for (var dc = 0; dc < colSpan; dc++) {
      occupied[row + dr][col + dc] = true;
    }
  }
}

(int col, int row)? _findFirstSlot(
  List<List<bool>> occupied,
  int startCol,
  int startRow,
  int colSpan,
  int rowSpan,
  int cols,
  int rows,
) {
  if (cols <= 0 || rows <= 0) return null;
  final total = cols * rows;
  final clampedRow = startRow < 0 ? 0 : startRow.clamp(0, rows - 1);
  final clampedCol = startCol < 0 ? 0 : startCol.clamp(0, cols - 1);
  final startIdx = clampedRow * cols + clampedCol;

  for (var offset = 0; offset < total; offset++) {
    final idx = (startIdx + offset) % total;
    final r = idx ~/ cols;
    final c = idx % cols;
    if (_canPlace(occupied, c, r, colSpan, rowSpan, cols, rows)) {
      return (c, r);
    }
  }
  return null;
}

int _readingOrder(DeckButton a, DeckButton b, int cols) {
  final aIdx = (a.row < 0 ? 999 : a.row) * cols + (a.col < 0 ? 999 : a.col);
  final bIdx = (b.row < 0 ? 999 : b.row) * cols + (b.col < 0 ? 999 : b.col);
  return aIdx.compareTo(bIdx);
}

GridReflowResult resolveGridLayout(
  List<DeckButton> source,
  int cols,
  int rows,
) {
  final occupied = List.generate(rows, (_) => List.filled(cols, false));
  final placed = <DeckButton>[];
  final pending = <DeckButton>[];

  for (final item in source) {
    final (cSpan, rSpan) = _normalizedSpan(item, cols, rows);
    final normalized = item.copyWith(colSpan: cSpan, rowSpan: rSpan);
    if (_canPlace(occupied, item.col, item.row, cSpan, rSpan, cols, rows)) {
      _markOccupied(occupied, item.col, item.row, cSpan, rSpan);
      placed.add(normalized);
    } else {
      pending.add(normalized);
    }
  }

  final displaced = <DeckButton>[];
  for (final item in pending) {
    final slot = _findFirstSlot(
      occupied,
      0,
      0,
      item.colSpan,
      item.rowSpan,
      cols,
      rows,
    );
    if (slot != null) {
      _markOccupied(occupied, slot.$1, slot.$2, item.colSpan, item.rowSpan);
      placed.add(item.copyWith(col: slot.$1, row: slot.$2));
    } else {
      displaced.add(item);
    }
  }
  return GridReflowResult(placed: placed, displaced: displaced);
}

GridReflowResult reflowWithPinnedItem(
  List<DeckButton> items,
  DeckButton pinned,
  int cols,
  int rows,
) {
  final occupied = List.generate(rows, (_) => List.filled(cols, false));
  final (pColSpan, pRowSpan) = _normalizedSpan(pinned, cols, rows);
  final pCol = pinned.col.clamp(0, cols - pColSpan);
  final pRow = pinned.row.clamp(0, rows - pRowSpan);
  final pinnedNorm = pinned.copyWith(
    col: pCol,
    row: pRow,
    colSpan: pColSpan,
    rowSpan: pRowSpan,
  );
  _markOccupied(occupied, pCol, pRow, pColSpan, pRowSpan);

  final placed = <DeckButton>[pinnedNorm];
  final others = items.where((b) => b.id != pinned.id).toList()
    ..sort((a, b) => _readingOrder(a, b, cols));

  final colliding = <DeckButton>[];
  for (final item in others) {
    final (cSpan, rSpan) = _normalizedSpan(item, cols, rows);
    final norm = item.copyWith(colSpan: cSpan, rowSpan: rSpan);
    if (_canPlace(occupied, norm.col, norm.row, cSpan, rSpan, cols, rows)) {
      _markOccupied(occupied, norm.col, norm.row, cSpan, rSpan);
      placed.add(norm);
    } else {
      colliding.add(norm);
    }
  }

  final displaced = <DeckButton>[];
  for (final item in colliding) {
    final slot = _findFirstSlot(
      occupied,
      item.col,
      item.row,
      item.colSpan,
      item.rowSpan,
      cols,
      rows,
    );
    if (slot != null) {
      _markOccupied(occupied, slot.$1, slot.$2, item.colSpan, item.rowSpan);
      placed.add(item.copyWith(col: slot.$1, row: slot.$2));
    } else {
      displaced.add(item);
    }
  }
  return GridReflowResult(placed: placed, displaced: displaced);
}

GridReflowResult insertAndPushItem(
  List<DeckButton> items,
  String draggedId,
  int targetCol,
  int targetRow,
  int cols,
  int rows,
) {
  final dragIdx = items.indexWhere((b) => b.id == draggedId);
  if (dragIdx < 0) return resolveGridLayout(items, cols, rows);

  final dragged = items[dragIdx];
  final (dColSpan, dRowSpan) = _normalizedSpan(dragged, cols, rows);
  final tCol = targetCol.clamp(0, cols - dColSpan);
  final tRow = targetRow.clamp(0, rows - dRowSpan);
  final pinned = dragged.copyWith(
    col: tCol,
    row: tRow,
    colSpan: dColSpan,
    rowSpan: dRowSpan,
  );

  final occupied = List.generate(rows, (_) => List.filled(cols, false));
  _markOccupied(occupied, tCol, tRow, dColSpan, dRowSpan);

  final targetLinear = tRow * cols + tCol;
  final placed = <DeckButton>[pinned];
  final others = items.where((b) => b.id != draggedId).toList()
    ..sort((a, b) => _readingOrder(a, b, cols));

  final toPush = <DeckButton>[];
  for (final item in others) {
    final (cSpan, rSpan) = _normalizedSpan(item, cols, rows);
    final norm = item.copyWith(colSpan: cSpan, rowSpan: rSpan);
    final itemLinear =
        (norm.row < 0 ? 999 : norm.row) * cols + (norm.col < 0 ? 999 : norm.col);
    if (itemLinear < targetLinear &&
        _canPlace(occupied, norm.col, norm.row, cSpan, rSpan, cols, rows)) {
      _markOccupied(occupied, norm.col, norm.row, cSpan, rSpan);
      placed.add(norm);
    } else {
      toPush.add(norm);
    }
  }

  final displaced = <DeckButton>[];
  for (final item in toPush) {
    final slot = _findFirstSlot(
      occupied,
      tCol,
      tRow,
      item.colSpan,
      item.rowSpan,
      cols,
      rows,
    );
    if (slot != null) {
      _markOccupied(occupied, slot.$1, slot.$2, item.colSpan, item.rowSpan);
      placed.add(item.copyWith(col: slot.$1, row: slot.$2));
    } else {
      displaced.add(item);
    }
  }
  return GridReflowResult(placed: placed, displaced: displaced);
}

bool _overlapsRect(
  int c1,
  int r1,
  int cs1,
  int rs1,
  int c2,
  int r2,
  int cs2,
  int rs2,
) {
  return c1 < c2 + cs2 && c1 + cs1 > c2 && r1 < r2 + rs2 && r1 + rs1 > r2;
}

(int col, int row)? _findNearestSlot(
  List<List<bool>> occupied,
  int origCol,
  int origRow,
  int colSpan,
  int rowSpan,
  int cols,
  int rows, {
  int? vacatedCol,
  int? vacatedRow,
  int vacatedColSpan = 0,
  int vacatedRowSpan = 0,
}) {
  (int, int)? best;
  var bestScore = 1 << 30;
  final anchorC = origCol < 0 ? 0 : origCol;
  final anchorR = origRow < 0 ? 0 : origRow;

  for (var r = 0; r <= rows - rowSpan; r++) {
    for (var c = 0; c <= cols - colSpan; c++) {
      if (!_canPlace(occupied, c, r, colSpan, rowSpan, cols, rows)) continue;
      final dist = (c - anchorC).abs() + (r - anchorR).abs();
      final inVacated = vacatedCol != null &&
          vacatedRow != null &&
          _overlapsRect(
            c,
            r,
            colSpan,
            rowSpan,
            vacatedCol,
            vacatedRow,
            vacatedColSpan,
            vacatedRowSpan,
          );
      final score = inVacated ? (r * cols + c) : (10000 + dist * 100 + r * cols + c);
      if (score < bestScore) {
        bestScore = score;
        best = (c, r);
      }
    }
  }
  return best;
}

/// Real-time Android-style multi-cell footprint drag reflow.
///
/// Multi-cell sliders reserve their full `cSpan × rSpan` footprint and move
/// only colliding tiles into nearest / vacated cells. `1×1` buttons over
/// `1×1` targets use `insertAndPushItem` for clean reading-order shifting.
GridReflowResult liveReflowForDrag(
  List<DeckButton> baseItems,
  String draggedId,
  int targetCol,
  int targetRow,
  int cols,
  int rows,
) {
  final dragIdx = baseItems.indexWhere((b) => b.id == draggedId);
  if (dragIdx < 0) return resolveGridLayout(baseItems, cols, rows);

  final dragged = baseItems[dragIdx];
  final (dColSpan, dRowSpan) = _normalizedSpan(dragged, cols, rows);
  final tCol = targetCol.clamp(0, cols - dColSpan);
  final tRow = targetRow.clamp(0, rows - dRowSpan);

  if (tCol == dragged.col && tRow == dragged.row) {
    return GridReflowResult(placed: List.of(baseItems));
  }

  final hitsMultiCellTarget = baseItems.any((b) {
    if (b.id == draggedId) return false;
    final (cs, rs) = _normalizedSpan(b, cols, rows);
    if (cs <= 1 && rs <= 1) return false;
    return _overlapsRect(tCol, tRow, dColSpan, dRowSpan, b.col, b.row, cs, rs);
  });

  if (dColSpan == 1 && dRowSpan == 1 && !hitsMultiCellTarget) {
    return insertAndPushItem(baseItems, draggedId, tCol, tRow, cols, rows);
  }

  final occupied = List.generate(rows, (_) => List.filled(cols, false));
  _markOccupied(occupied, tCol, tRow, dColSpan, dRowSpan);

  final pinned = dragged.copyWith(
    col: tCol,
    row: tRow,
    colSpan: dColSpan,
    rowSpan: dRowSpan,
  );
  final placed = <DeckButton>[pinned];
  final colliding = <DeckButton>[];

  for (final item in baseItems) {
    if (item.id == draggedId) continue;
    final (cSpan, rSpan) = _normalizedSpan(item, cols, rows);
    final norm = item.copyWith(colSpan: cSpan, rowSpan: rSpan);
    if (_canPlace(occupied, norm.col, norm.row, cSpan, rSpan, cols, rows)) {
      _markOccupied(occupied, norm.col, norm.row, cSpan, rSpan);
      placed.add(norm);
    } else {
      colliding.add(norm);
    }
  }

  colliding.sort((a, b) {
    final areaCmp = (b.colSpan * b.rowSpan).compareTo(a.colSpan * a.rowSpan);
    if (areaCmp != 0) return areaCmp;
    return _readingOrder(a, b, cols);
  });

  final displaced = <DeckButton>[];
  for (final item in colliding) {
    final slot = _findNearestSlot(
      occupied,
      item.col,
      item.row,
      item.colSpan,
      item.rowSpan,
      cols,
      rows,
      vacatedCol: dragged.col >= 0 ? dragged.col : null,
      vacatedRow: dragged.row >= 0 ? dragged.row : null,
      vacatedColSpan: dColSpan,
      vacatedRowSpan: dRowSpan,
    );
    if (slot != null) {
      _markOccupied(occupied, slot.$1, slot.$2, item.colSpan, item.rowSpan);
      placed.add(item.copyWith(col: slot.$1, row: slot.$2));
    } else {
      displaced.add(item);
    }
  }
  return GridReflowResult(placed: placed, displaced: displaced);
}
