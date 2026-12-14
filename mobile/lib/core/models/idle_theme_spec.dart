import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/theme/app_theme.dart';

enum IdleLayoutPreset {
  clusterRightClockLeft,
  clusterLeftClockRight,
  clusterBottomRightClockTopLeft,
  clusterBottomLeftClockTopRight;

  static IdleLayoutPreset parse(String? raw) {
    switch (raw) {
      case 'cluster_left_clock_right':
        return IdleLayoutPreset.clusterLeftClockRight;
      case 'cluster_bottom_right_clock_top_left':
        return IdleLayoutPreset.clusterBottomRightClockTopLeft;
      case 'cluster_bottom_left_clock_top_right':
        return IdleLayoutPreset.clusterBottomLeftClockTopRight;
      case 'cluster_right_clock_left':
      default:
        return IdleLayoutPreset.clusterRightClockLeft;
    }
  }

  bool get isClusterOnLeft =>
      this == IdleLayoutPreset.clusterLeftClockRight ||
      this == IdleLayoutPreset.clusterBottomLeftClockTopRight;

  bool get isBottomCorner =>
      this == IdleLayoutPreset.clusterBottomRightClockTopLeft ||
      this == IdleLayoutPreset.clusterBottomLeftClockTopRight;
}

class IdleThemeSpec {
  const IdleThemeSpec({
    this.themeId = 'notion_dark',
    this.themeName = 'Notion Warm Dark',
    this.source = 'local',
    this.layoutPreset = IdleLayoutPreset.clusterRightClockLeft,
    this.scrimOpacity = 0.34,
    this.showPomodoro = true,
    this.fontStyle = 'sans',
    this.bgHex = '#191919',
    this.surfaceHex = '#232323',
    this.borderHex = '#373737',
    this.textPrimaryHex = '#EBEBEB',
    this.textSecondaryHex = '#A6A6A6',
    this.accentHex = '#38BDF8',
    this.wallpaperSource = 'Windows',
    this.wallpaperEtag = '',
  });

  final String themeId;
  final String themeName;
  final String source;
  final IdleLayoutPreset layoutPreset;
  final double scrimOpacity;
  final bool showPomodoro;
  final String fontStyle;
  final String bgHex;
  final String surfaceHex;
  final String borderHex;
  final String textPrimaryHex;
  final String textSecondaryHex;
  final String accentHex;
  final String wallpaperSource;
  final String wallpaperEtag;

  Color get surfaceColor => parseHexColor(surfaceHex).withAlpha(210);
  Color get borderColor => parseHexColor(borderHex);
  Color get textPrimaryColor => parseHexColor(textPrimaryHex);
  Color get textSecondaryColor => parseHexColor(textSecondaryHex);
  Color get accentColor => parseHexColor(accentHex);

  factory IdleThemeSpec.fromJson(Map<String, dynamic> json) {
    final scrimRaw = (json['scrimOpacity'] as num?)?.toDouble() ?? 0.34;
    return IdleThemeSpec(
      themeId: json['themeId'] as String? ?? 'notion_dark',
      themeName: json['themeName'] as String? ?? 'Notion Warm Dark',
      source: json['source'] as String? ?? 'local',
      layoutPreset: IdleLayoutPreset.parse(json['layoutPreset'] as String?),
      scrimOpacity: scrimRaw.clamp(0.20, 0.55),
      showPomodoro: json['showPomodoro'] as bool? ?? true,
      fontStyle: json['fontStyle'] as String? ?? 'sans',
      bgHex: json['bg'] as String? ?? '#191919',
      surfaceHex: json['surface'] as String? ?? '#232323',
      borderHex: json['border'] as String? ?? '#373737',
      textPrimaryHex: json['textPrimary'] as String? ?? '#EBEBEB',
      textSecondaryHex: json['textSecondary'] as String? ?? '#A6A6A6',
      accentHex: json['accent'] as String? ?? '#38BDF8',
      wallpaperSource: json['wallpaperSource'] as String? ?? 'Windows',
      wallpaperEtag: json['wallpaperEtag'] as String? ?? '',
    );
  }

  static IdleThemeSpec resolve(IdleThemeSpec? aiSpec, String themeOverrideId) {
    final base = aiSpec ?? const IdleThemeSpec();
    if (themeOverrideId == 'auto' || themeOverrideId.isEmpty) {
      return base;
    }
    final palette = kNotionThemes.cast<NotionPalette?>().firstWhere(
          (p) => p?.id == themeOverrideId,
          orElse: () => null,
        );
    if (palette == null) return base;
    return IdleThemeSpec(
      themeId: palette.id,
      themeName: palette.name,
      source: 'manual',
      layoutPreset: base.layoutPreset,
      scrimOpacity: base.scrimOpacity,
      showPomodoro: base.showPomodoro,
      fontStyle: palette.fontStyle,
      bgHex: palette.bgHex,
      surfaceHex: palette.surfaceHex,
      borderHex: palette.borderHex,
      textPrimaryHex: palette.textPrimaryHex,
      textSecondaryHex: palette.textSecondaryHex,
      accentHex: palette.accentHex,
      wallpaperSource: base.wallpaperSource,
      wallpaperEtag: base.wallpaperEtag,
    );
  }
}

class NotionPalette {
  const NotionPalette({
    required this.id,
    required this.name,
    required this.bgHex,
    required this.surfaceHex,
    required this.borderHex,
    required this.textPrimaryHex,
    required this.textSecondaryHex,
    required this.accentHex,
    required this.fontStyle,
  });

  final String id;
  final String name;
  final String bgHex;
  final String surfaceHex;
  final String borderHex;
  final String textPrimaryHex;
  final String textSecondaryHex;
  final String accentHex;
  final String fontStyle;

  Color get accentColor => parseHexColor(accentHex);
  Color get surfaceColor => parseHexColor(surfaceHex);
}

const List<NotionPalette> kNotionThemes = [
  NotionPalette(
    id: 'notion_dark',
    name: 'Notion Dark',
    bgHex: '#191919',
    surfaceHex: '#232323',
    borderHex: '#373737',
    textPrimaryHex: '#EBEBEB',
    textSecondaryHex: '#A6A6A6',
    accentHex: '#38BDF8',
    fontStyle: 'sans',
  ),
  NotionPalette(
    id: 'dark_academia',
    name: 'Dark Academia',
    bgHex: '#160D09',
    surfaceHex: '#1F1711',
    borderHex: '#343129',
    textPrimaryHex: '#D8DEE9',
    textSecondaryHex: '#C19A5C',
    accentHex: '#EDA033',
    fontStyle: 'serif',
  ),
  NotionPalette(
    id: 'tokyo_night',
    name: 'Tokyo Night',
    bgHex: '#1A1B26',
    surfaceHex: '#24283B',
    borderHex: '#414868',
    textPrimaryHex: '#C0CAF5',
    textSecondaryHex: '#9AA5CE',
    accentHex: '#7AA2F7',
    fontStyle: 'mono',
  ),
  NotionPalette(
    id: 'nord',
    name: 'Nord Arctic',
    bgHex: '#2E3440',
    surfaceHex: '#3B4252',
    borderHex: '#4C566A',
    textPrimaryHex: '#ECEFF4',
    textSecondaryHex: '#88C0D0',
    accentHex: '#88C0D0',
    fontStyle: 'sans',
  ),
  NotionPalette(
    id: 'dracula',
    name: 'Dracula Dusk',
    bgHex: '#282A36',
    surfaceHex: '#343746',
    borderHex: '#44475A',
    textPrimaryHex: '#F8F8F2',
    textSecondaryHex: '#BD93F9',
    accentHex: '#FF79C6',
    fontStyle: 'mono',
  ),
  NotionPalette(
    id: 'moonlight',
    name: 'Moonlight',
    bgHex: '#1E2030',
    surfaceHex: '#222436',
    borderHex: '#3B3F5C',
    textPrimaryHex: '#C8D3F5',
    textSecondaryHex: '#828BB8',
    accentHex: '#82AAFF',
    fontStyle: 'sans',
  ),
  NotionPalette(
    id: 'github_dark',
    name: 'GitHub Dark',
    bgHex: '#0D1117',
    surfaceHex: '#161B22',
    borderHex: '#30363D',
    textPrimaryHex: '#E6EDF3',
    textSecondaryHex: '#8B949E',
    accentHex: '#58A6FF',
    fontStyle: 'sans',
  ),
  NotionPalette(
    id: 'deep_dark',
    name: 'Deep Obsidian',
    bgHex: '#090B10',
    surfaceHex: '#111622',
    borderHex: '#263044',
    textPrimaryHex: '#F1F5F9',
    textSecondaryHex: '#94A3B8',
    accentHex: '#38BDF8',
    fontStyle: 'sans',
  ),
  NotionPalette(
    id: 'dark_green',
    name: 'Dark Emerald',
    bgHex: '#0B1612',
    surfaceHex: '#12241D',
    borderHex: '#244337',
    textPrimaryHex: '#E2F1EA',
    textSecondaryHex: '#74C69D',
    accentHex: '#52B788',
    fontStyle: 'serif',
  ),
  NotionPalette(
    id: 'forest_night',
    name: 'Forest Mist',
    bgHex: '#1B231D',
    surfaceHex: '#242E27',
    borderHex: '#38473D',
    textPrimaryHex: '#E6EAE3',
    textSecondaryHex: '#A7C080',
    accentHex: '#A7C080',
    fontStyle: 'serif',
  ),
];
