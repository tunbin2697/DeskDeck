import 'package:flutter_test/flutter_test.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/features/deck/grid_layout_engine.dart';

DeckButton _btn(String id, int col, int row, {String? label}) {
  return DeckButton(
    id: id,
    label: label ?? id,
    icon: 'apps',
    colorHex: '#3B82F6',
    action: 'volume_up',
    col: col,
    row: row,
  );
}

DeckButton _slider(
  String id,
  int col,
  int row, {
  int colSpan = 2,
  int rowSpan = 1,
}) {
  return DeckButton(
    id: id,
    label: id,
    icon: 'volume_up',
    colorHex: '#3B82F6',
    action: 'volume_set',
    kind: 'slider',
    col: col,
    row: row,
    colSpan: colSpan,
    rowSpan: rowSpan,
  );
}

void main() {
  test('insertAndPushItem inserts dragged item and shifts following tiles without swap', () {
    final items = [
      _btn('A', 0, 0),
      _btn('B', 1, 0),
      _btn('C', 2, 0),
      _btn('D', 3, 0),
    ];

    final res = insertAndPushItem(items, 'D', 1, 0, 5, 3);
    expect(res.displaced, isEmpty);

    final pos = {for (final b in res.placed) b.id: (b.col, b.row)};
    expect(pos['A'], (0, 0));
    expect(pos['D'], (1, 0));
    expect(pos['B'], (2, 0));
    expect(pos['C'], (3, 0));
  });

  test('reflowWithPinnedItem handles rotating 2x1 slider to 1x2 and expanding to 3x1', () {
    final initial = [
      _slider('vol', 0, 0, colSpan: 2, rowSpan: 1),
      _btn('B1', 0, 1),
      _btn('B2', 2, 0),
    ];

    // Rotate 2x1 -> 1x2 at (0,0): collides with B1 at (0,1), pushes B1 cleanly
    final rotated = reflowWithPinnedItem(
      initial,
      _slider('vol', 0, 0, colSpan: 1, rowSpan: 2),
      5,
      3,
    );
    expect(rotated.displaced, isEmpty);
    final rotPos = {for (final b in rotated.placed) b.id: (b.col, b.row, b.colSpan, b.rowSpan)};
    expect(rotPos['vol'], (0, 0, 1, 2));
    expect(rotPos['B2'], (2, 0, 1, 1));
    expect(rotPos['B1'], isNotNull);
    expect(rotPos['B1']!.$1 == 0 && rotPos['B1']!.$2 == 1, isFalse);

    // Expand 2x1 -> 3x1 at (0,0): collides with B2 at (2,0), pushes B2 to free slot
    final widened = reflowWithPinnedItem(
      initial,
      _slider('vol', 0, 0, colSpan: 3, rowSpan: 1),
      5,
      3,
    );
    expect(widened.displaced, isEmpty);
    final widePos = {for (final b in widened.placed) b.id: (b.col, b.row)};
    expect(widePos['vol'], (0, 0));
    expect(widePos['B2'], isNot((2, 0)));
  });

  test('reflowWithPinnedItem reports displaced items when grid is full', () {
    // 2x2 grid completely filled with 4 items
    final items = [
      _slider('vol', 0, 0, colSpan: 1, rowSpan: 1),
      _btn('Right', 1, 0, label: 'RightBtn'),
      _btn('BottomLeft', 0, 1, label: 'BottomLeftBtn'),
      _btn('BottomRight', 1, 1, label: 'BottomRightBtn'),
    ];

    // Expand 'vol' to 2x1 on full 2x2 grid -> 1 item cannot fit anymore
    final res = reflowWithPinnedItem(
      items,
      _slider('vol', 0, 0, colSpan: 2, rowSpan: 1),
      2,
      2,
    );
    expect(res.placed.length, 3);
    expect(res.displaced.length, 1);
    expect(res.displaced.first.label, 'RightBtn');
  });

  test('liveReflowForDrag handles 2x1 slider moving across buttons without scrambling non-colliding tiles', () {
    final base = [
      _slider('vol', 0, 0, colSpan: 2, rowSpan: 1),
      _btn('A', 2, 0),
      _btn('B', 3, 0),
      _btn('C', 4, 0),
    ];

    // Drag to (1,0): only A collides -> A fills vacated (0,0), B & C stay put
    final step1 = liveReflowForDrag(base, 'vol', 1, 0, 5, 3);
    expect(step1.displaced, isEmpty);
    final pos1 = {for (final b in step1.placed) b.id: (b.col, b.row)};
    expect(pos1['vol'], (1, 0));
    expect(pos1['A'], (0, 0));
    expect(pos1['B'], (3, 0));
    expect(pos1['C'], (4, 0));

    // Drag further to (2,0): A & B collide -> move to vacated (0,0) and (1,0), C stays put
    final step2 = liveReflowForDrag(base, 'vol', 2, 0, 5, 3);
    expect(step2.displaced, isEmpty);
    final pos2 = {for (final b in step2.placed) b.id: (b.col, b.row)};
    expect(pos2['vol'], (2, 0));
    expect(pos2['A'], (0, 0));
    expect(pos2['B'], (1, 0));
    expect(pos2['C'], (4, 0));
  });

  test('liveReflowForDrag handles 1x2 vertical slider over stacked 1x1 buttons', () {
    final base = [
      _slider('bright', 0, 0, colSpan: 1, rowSpan: 2),
      _btn('T1', 1, 0),
      _btn('T2', 1, 1),
      _btn('Stay', 2, 0),
    ];

    final res = liveReflowForDrag(base, 'bright', 1, 0, 5, 3);
    expect(res.displaced, isEmpty);
    final pos = {for (final b in res.placed) b.id: (b.col, b.row)};
    expect(pos['bright'], (1, 0));
    expect(pos['T1'], (0, 0));
    expect(pos['T2'], (0, 1));
    expect(pos['Stay'], (2, 0));
  });
}
