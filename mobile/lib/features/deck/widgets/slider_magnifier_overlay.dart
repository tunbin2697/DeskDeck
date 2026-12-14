import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/network/desk_client.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/deck/widgets/slider_widget_tile.dart';

/// Shows a floating loupe-magnified slider near [anchorRect], clamped safely
/// within screen margins so vertical or horizontal sliders are never clipped.
Future<void> showSliderMagnifierOverlay({
  required BuildContext context,
  required DeckButton item,
  required DeskClient client,
  required Rect anchorRect,
  Color? surfaceColor,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Đóng thanh trượt',
    barrierColor: const Color(0x73000000),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (ctx, _, _) {
      final layout = computeMagnifierLayout(
        screenSize: MediaQuery.sizeOf(ctx),
        anchorRect: anchorRect,
        isVertical: item.isVerticalSlider,
      );
      final accent = parseHexColor(item.colorHex);

      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => Navigator.pop(ctx),
            ),
          ),
          Positioned(
            left: layout.rect.left,
            top: layout.rect.top,
            width: layout.rect.width,
            height: layout.rect.height,
            child: _MagnifierCard(
              accent: accent,
              child: SliderWidgetTile(
                item: item,
                client: client,
                editMode: false,
                compact: false,
                surfaceColor: surfaceColor,
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: curved, child: child),
      );
    },
  );
}

class MagnifierLayout {
  const MagnifierLayout({required this.rect, required this.dragExtent});
  final Rect rect;
  final double dragExtent;
}

MagnifierLayout computeMagnifierLayout({
  required Size screenSize,
  required Rect anchorRect,
  required bool isVertical,
}) {
  final zoomedW = isVertical
      ? 96.0
      : (anchorRect.width * 1.75).clamp(260.0, screenSize.width - 36.0);
  final zoomedH = isVertical
      ? (anchorRect.height * 1.75).clamp(210.0, screenSize.height - 36.0)
      : 78.0;
  final left = (anchorRect.center.dx - zoomedW / 2)
      .clamp(18.0, (screenSize.width - zoomedW - 18.0).clamp(18.0, screenSize.width));
  final top = (anchorRect.center.dy - zoomedH / 2)
      .clamp(18.0, (screenSize.height - zoomedH - 18.0).clamp(18.0, screenSize.height));
  return MagnifierLayout(
    rect: Rect.fromLTWH(left, top, zoomedW, zoomedH),
    dragExtent: isVertical ? zoomedH : zoomedW,
  );
}

/// Inserts a non-blocking live loupe overlay that stays open while the user
/// drags in one continuous gesture and removes cleanly on pointer release.
OverlayEntry insertLiveSliderMagnifier({
  required BuildContext context,
  required DeckButton item,
  required DeskClient client,
  required Rect anchorRect,
  Color? surfaceColor,
}) {
  final layout = computeMagnifierLayout(
    screenSize: MediaQuery.sizeOf(context),
    anchorRect: anchorRect,
    isVertical: item.isVerticalSlider,
  );
  final accent = parseHexColor(item.colorHex);
  final entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0x55000000))),
          Positioned(
            left: layout.rect.left,
            top: layout.rect.top,
            width: layout.rect.width,
            height: layout.rect.height,
            child: _MagnifierCard(
              accent: accent,
              child: SliderWidgetTile(
                item: item,
                client: client,
                editMode: false,
                compact: false,
                surfaceColor: surfaceColor,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
  return entry;
}

void updateMonitorBrightnessState(DeskClient client, int idx, int target) {
  final mixer = client.mixerState.value;
  final list = List<MonitorItem>.from(mixer.monitors);
  final pos = list.indexWhere((m) => m.id == idx);
  if (pos >= 0) {
    final old = list[pos];
    list[pos] = MonitorItem(id: old.id, name: old.name, brightness: target);
  } else if (list.isNotEmpty) {
    final old = list.first;
    list[0] = MonitorItem(id: old.id, name: old.name, brightness: target);
  } else {
    list.add(MonitorItem(id: idx, name: 'Monitor', brightness: target));
  }
  client.mixerState.value = MixerState(
    audioSessions: mixer.audioSessions,
    monitors: list,
  );
}

void updateAppVolumeState(DeskClient client, String appId, int target) {
  if (appId.isEmpty) return;
  final mixer = client.mixerState.value;
  final list = List<AudioSessionItem>.from(mixer.audioSessions);
  final pos = list.indexWhere((s) => s.id == appId);
  if (pos >= 0) {
    final old = list[pos];
    list[pos] = AudioSessionItem(
      id: old.id,
      name: old.name,
      volume: target,
      muted: old.muted,
    );
    client.mixerState.value = MixerState(
      audioSessions: list,
      monitors: mixer.monitors,
    );
  }
}

class _MagnifierCard extends StatelessWidget {
  const _MagnifierCard({required this.accent, required this.child});

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: accent.withAlpha(90),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: child,
    );
  }
}
