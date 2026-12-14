import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

class DeckBackgroundLayer extends StatelessWidget {
  const DeckBackgroundLayer({
    super.key,
    required this.style,
    this.bingImageUrl,
    this.pcWallpaperUrl,
    this.animeImageUrl,
    this.authHeaders,
    this.scrimOpacity = 0.48,
  });

  final DeckBackgroundStyle style;
  final String? bingImageUrl;
  final String? pcWallpaperUrl;
  final String? animeImageUrl;
  final Map<String, String>? authHeaders;
  final double scrimOpacity;

  Widget _buildNetworkBackdrop(String? url, {Map<String, String>? headers}) {
    final scrimAlpha = (scrimOpacity.clamp(0.18, 0.72) * 255).round();
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0B1120), Color(0xFF162032)],
            ),
          ),
        ),
        if (url != null && url.isNotEmpty)
          RepaintBoundary(
            child: Image(
              image: ResizeImage(
                NetworkImage(url, headers: headers),
                width: 720,
              ),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              filterQuality: FilterQuality.low,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ColoredBox(color: Color.fromARGB(scrimAlpha, 8, 11, 16)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (style) {
      case DeckBackgroundStyle.solidDark:
        return const ColoredBox(color: AppColors.bgBase);
      case DeckBackgroundStyle.gradientSunset:
        return const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF140F23), Color(0xFF231838), Color(0xFF131926)],
            ),
          ),
        );
      case DeckBackgroundStyle.gradientOcean:
        return const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0A1426), Color(0xFF102A43), Color(0xFF0B1F2E)],
            ),
          ),
        );
      case DeckBackgroundStyle.bingDaily:
        return _buildNetworkBackdrop(bingImageUrl);
      case DeckBackgroundStyle.windowsPc:
        return _buildNetworkBackdrop(pcWallpaperUrl, headers: authHeaders);
      case DeckBackgroundStyle.animeOnline:
        return _buildNetworkBackdrop(animeImageUrl ?? bingImageUrl);
    }
  }
}
