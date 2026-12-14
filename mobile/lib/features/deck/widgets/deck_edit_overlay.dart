import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/deck/widgets/deck_tile.dart';
import 'package:deskdeck_mobile/features/deck/widgets/slider_widget_tile.dart';

Widget buildDeckTileContent({
  required DeckButton item,
  required DeskClient client,
  required bool editMode,
  required VoidCallback onTapNormal,
  required VoidCallback onTapEdit,
  required VoidCallback? onLongPress,
  required VoidCallback onDelete,
  bool compact = false,
  Color? surfaceColor,
  void Function(Rect globalRect)? onTapMagnify,
  String? iconImageUrl,
  bool isOverlay = false,
}) {
  if (item.isSlider) {
    return SliderWidgetTile(
      key: isOverlay ? null : ValueKey('slider_${item.id}'),
      item: item,
      client: client,
      editMode: editMode,
      compact: compact,
      surfaceColor: surfaceColor,
      onTapEdit: onTapEdit,
      onDelete: onDelete,
      onTapMagnify: onTapMagnify,
    );
  }
  return DeckTile(
    key: isOverlay ? null : ValueKey('btn_${item.id}'),
    button: item,
    editMode: editMode,
    compact: compact,
    surfaceColor: surfaceColor,
    iconImageUrl: iconImageUrl,
    authHeaders: client.authHeaders,
    onTap: editMode ? onTapEdit : onTapNormal,
    onLongPress: onLongPress,
    onDelete: onDelete,
  );
}

List<Widget> buildDeckEmptySlots({
  required int cols,
  required int rows,
  required double cellW,
  required double cellH,
  required double gap,
  required List<DeckButton> items,
  required void Function(int col, int row) onAddAt,
  int rowOffset = 0,
  int? visibleRows,
}) {
  final vRows = visibleRows ?? rows;
  final occupied = List.generate(rows, (_) => List.filled(cols, false));
  for (final it in items) {
    for (var dr = 0; dr < it.rowSpan; dr++) {
      for (var dc = 0; dc < it.colSpan; dc++) {
        final r = it.row + dr;
        final c = it.col + dc;
        if (r >= 0 && r < rows && c >= 0 && c < cols) {
          occupied[r][c] = true;
        }
      }
    }
  }

  final slots = <Widget>[];
  for (var vr = 0; vr < vRows; vr++) {
    final r = vr + rowOffset;
    if (r < 0 || r >= rows) continue;
    for (var c = 0; c < cols; c++) {
      if (occupied[r][c]) continue;
      slots.add(
        Positioned(
          left: c * (cellW + gap),
          top: vr * (cellH + gap),
          width: cellW,
          height: cellH,
          child: InkWell(
            onTap: () => onAddAt(c, r),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0x70141923),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(
                Icons.add_rounded,
                color: AppColors.textSecondary,
                size: 22,
              ),
            ),
          ),
        ),
      );
    }
  }
  return slots;
}

Widget buildDeckEditToolbar({
  required bool saving,
  required VoidCallback onSave,
  required VoidCallback onCancel,
}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 80, 4),
    child: Row(
      children: [
        FilledButton.icon(
          onPressed: saving ? null : onSave,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accentGreen,
            foregroundColor: AppColors.bgBase,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          ),
          icon: const Icon(Icons.check_rounded, size: 17),
          label: Text(
            saving ? 'Đang lưu...' : 'Xong',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: saving ? null : onCancel,
          child: const Text('Hủy'),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Kéo để sắp xếp trực tiếp • Chạm để sửa • Bấm + để thêm',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
          ),
        ),
      ],
    ),
  );
}

Future<bool> confirmDeckDisplacement(
  BuildContext context,
  List<DeckButton> displaced,
) async {
  final displacedLabels = displaced.map((b) => '• ${b.label}').join('\n');
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.bgSurface,
      title: const Text(
        'Lưới không đủ chỗ',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: Text(
        'Đổi kích thước/vị trí sẽ đẩy ${displaced.length} nút ra khỏi lưới:\n\n'
        '$displacedLabels\n\nBạn có muốn tiếp tục không?',
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accentRed,
            foregroundColor: Colors.white,
          ),
          child: const Text('Xác nhận & Đẩy nút'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

Widget buildDeckDragGhost({
  required DeckButton item,
  required int cols,
  required int rows,
  required double cellW,
  required double cellH,
  required double gap,
  required int hoverCol,
  required int hoverRow,
  required bool valid,
  int rowOffset = 0,
}) {
  final cSpan = (item.isSlider ? item.colSpan : 1).clamp(1, cols);
  final rSpan = (item.isSlider ? item.rowSpan : 1).clamp(1, rows);
  final w = cellW * cSpan + gap * (cSpan - 1);
  final h = cellH * rSpan + gap * (rSpan - 1);
  final color = valid ? AppColors.accentBlue : AppColors.accentRed;

  return AnimatedPositioned(
    key: const ValueKey('drag_ghost'),
    duration: const Duration(milliseconds: 140),
    curve: Curves.easeOutCubic,
    left: hoverCol * (cellW + gap),
    top: (hoverRow - rowOffset) * (cellH + gap),
    width: w,
    height: h,
    child: IgnorePointer(
      child: Container(
        decoration: BoxDecoration(
          color: color.withAlpha(36),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color, width: 2),
        ),
      ),
    ),
  );
}

Widget buildDeckFloatingOverlay({
  required DeckButton item,
  required DeskClient client,
  required bool editMode,
  required int cols,
  required int rows,
  required double cellW,
  required double cellH,
  required double gap,
  required Offset dragTopLeft,
  Color? surfaceColor,
  String? iconImageUrl,
}) {
  final cSpan = (item.isSlider ? item.colSpan : 1).clamp(1, cols);
  final rSpan = (item.isSlider ? item.rowSpan : 1).clamp(1, rows);
  final w = cellW * cSpan + gap * (cSpan - 1);
  final h = cellH * rSpan + gap * (rSpan - 1);

  return Positioned(
    left: dragTopLeft.dx,
    top: dragTopLeft.dy,
    width: w,
    height: h,
    child: IgnorePointer(
      child: Transform.scale(
        scale: 1.04,
        child: Opacity(
          opacity: 0.92,
          child: buildDeckTileContent(
            item: item,
            client: client,
            editMode: editMode,
            surfaceColor: surfaceColor,
            iconImageUrl: iconImageUrl,
            onTapNormal: () {},
            onTapEdit: () {},
            onLongPress: null,
            onDelete: () {},
            isOverlay: true,
          ),
        ),
      ),
    ),
  );
}

Widget buildDeckPagingRail({
  required int currentPage,
  required int totalPages,
  required VoidCallback? onPrev,
  required VoidCallback? onNext,
  Color? surfaceColor,
}) {
  final bg = surfaceColor?.withAlpha(210) ?? const Color(0xD9141923);
  return Padding(
    padding: const EdgeInsets.only(left: 8),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            onTap: onPrev,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 38,
              height: 44,
              child: Icon(
                Icons.keyboard_arrow_up_rounded,
                color: onPrev != null
                    ? AppColors.accentBlue
                    : AppColors.textSecondary.withAlpha(90),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${currentPage + 1}/$totalPages',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            onTap: onNext,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 38,
              height: 44,
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: onNext != null
                    ? AppColors.accentBlue
                    : AppColors.textSecondary.withAlpha(90),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
