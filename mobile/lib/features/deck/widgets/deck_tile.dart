import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

class DeckTile extends StatefulWidget {
  const DeckTile({
    super.key,
    required this.button,
    required this.onTap,
    this.onLongPress,
    this.editMode = false,
    this.compact = false,
    this.surfaceColor,
    this.onDelete,
    this.iconImageUrl,
    this.authHeaders,
  });

  final DeckButton button;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool editMode;
  final bool compact;
  final Color? surfaceColor;
  final VoidCallback? onDelete;
  final String? iconImageUrl;
  final Map<String, String>? authHeaders;

  static IconData resolveIcon(String name) {
    switch (name) {
      case 'volume_up':
        return Icons.volume_up_rounded;
      case 'volume_down':
        return Icons.volume_down_rounded;
      case 'volume_off':
        return Icons.volume_off_rounded;
      case 'play_arrow':
        return Icons.play_arrow_rounded;
      case 'skip_next':
        return Icons.skip_next_rounded;
      case 'skip_previous':
        return Icons.skip_previous_rounded;
      case 'folder':
        return Icons.folder_rounded;
      case 'edit_note':
        return Icons.edit_note_rounded;
      case 'calculate':
        return Icons.calculate_rounded;
      case 'public':
        return Icons.public_rounded;
      case 'terminal':
        return Icons.terminal_rounded;
      case 'speed':
        return Icons.speed_rounded;
      case 'music_note':
        return Icons.music_note_rounded;
      case 'code':
        return Icons.code_rounded;
      case 'lock':
        return Icons.lock_rounded;
      case 'screenshot':
        return Icons.screenshot_monitor_rounded;
      default:
        return Icons.apps_rounded;
    }
  }

  @override
  State<DeckTile> createState() => _DeckTileState();
}

class _DeckTileState extends State<DeckTile> {
  bool _pressed = false;

  void _handleTap() {
    HapticFeedback.lightImpact();
    widget.onTap();
  }

  Widget _buildIconContent(Color accent) {
    final imgUrl = widget.iconImageUrl;
    if ((widget.button.iconType == 'host_asset' ||
            widget.button.iconType == 'url') &&
        imgUrl != null &&
        imgUrl.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: Image(
          image: ResizeImage(
            NetworkImage(
              imgUrl,
              headers: widget.button.iconType == 'host_asset'
                  ? widget.authHeaders
                  : null,
            ),
            width: 84,
          ),
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Icon(
            DeckTile.resolveIcon(widget.button.icon),
            color: accent,
            size: 24,
          ),
        ),
      );
    }
    return Icon(
      DeckTile.resolveIcon(widget.button.icon),
      color: accent,
      size: 24,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = parseHexColor(widget.button.colorHex);
    return RepaintBoundary(
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Material(
              color: widget.surfaceColor != null
                  ? widget.surfaceColor!.withAlpha(widget.compact ? 196 : 220)
                  : (widget.compact
                      ? const Color(0xBD141923)
                      : const Color(0xD9141923)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(widget.compact ? 10 : 14),
                side: BorderSide(
                  color: (widget.compact || widget.editMode || _pressed)
                      ? accent
                      : AppColors.border,
                  width: (widget.compact || widget.editMode) ? 1.5 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _handleTap,
                onLongPress: widget.onLongPress,
                onTapDown: (_) => setState(() => _pressed = true),
                onTapUp: (_) => setState(() => _pressed = false),
                onTapCancel: () => setState(() => _pressed = false),
                splashColor: accent.withAlpha(45),
                highlightColor: accent.withAlpha(20),
                child: widget.compact
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: accent.withAlpha(34),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: _buildIconContent(accent),
                            ),
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          Container(height: 3, color: accent),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 6),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: accent.withAlpha(34),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: _buildIconContent(accent),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    widget.button.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            if (widget.editMode && widget.onDelete != null)
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: widget.onDelete,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: AppColors.accentRed,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
