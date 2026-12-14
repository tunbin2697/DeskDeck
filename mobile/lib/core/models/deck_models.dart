export 'package:deskdeck_mobile/core/models/device_settings.dart';
export 'package:deskdeck_mobile/core/models/idle_theme_spec.dart';

enum ConnectionPhase {
  disconnected,
  connecting,
  connected,
  reconnecting,
  unauthorized,
}

class DiscoveredHost {
  const DiscoveredHost({
    required this.ip,
    required this.port,
    required this.name,
  });

  final String ip;
  final int port;
  final String name;
}

class HostCredentials {
  const HostCredentials({
    required this.ip,
    required this.port,
    required this.token,
    required this.hostName,
  });

  final String ip;
  final int port;
  final String token;
  final String hostName;

  String get httpBase => 'http://$ip:$port';
  String get wsUrl => 'ws://$ip:$port/ws';
}

class DeckButton {
  const DeckButton({
    required this.id,
    required this.label,
    required this.icon,
    this.iconType = 'material',
    required this.colorHex,
    required this.action,
    this.target,
    this.kind = 'button',
    this.col = -1,
    this.row = -1,
    this.colSpan = 1,
    this.rowSpan = 1,
    this.sliderKind = 'master_volume',
    this.monitorIndex = 0,
    this.step = 5,
  });

  final String id;
  final String label;
  final String icon;
  final String iconType;
  final String colorHex;
  final String action;
  final String? target;
  final String kind;
  final int col;
  final int row;
  final int colSpan;
  final int rowSpan;
  final String sliderKind;
  final int monitorIndex;
  final int step;

  bool get isSlider => kind == 'slider';
  bool get isVerticalSlider => kind == 'slider' && rowSpan > 1;

  factory DeckButton.fromJson(Map<String, dynamic> json) {
    final kind = json['kind'] as String? ?? 'button';
    final rawRowSpan =
        ((json['rowSpan'] as num?)?.toInt() ?? 1).clamp(1, 3);
    final rowSpan = kind == 'slider' ? rawRowSpan : 1;
    var colSpan = ((json['colSpan'] as num?)?.toInt() ?? (kind == 'slider' ? 2 : 1))
        .clamp(1, 3);
    if (kind == 'button' || rowSpan > 1) {
      colSpan = 1;
    }
    return DeckButton(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      icon: json['icon'] as String? ?? 'apps',
      iconType: json['iconType'] as String? ?? 'material',
      colorHex: json['color'] as String? ?? '#38BDF8',
      action: json['action'] as String? ?? 'launch_app',
      target: json['target'] as String?,
      kind: kind,
      col: (json['col'] as num?)?.toInt() ?? -1,
      row: (json['row'] as num?)?.toInt() ?? -1,
      colSpan: colSpan,
      rowSpan: rowSpan,
      sliderKind: json['sliderKind'] as String? ?? 'master_volume',
      monitorIndex: (json['monitorIndex'] as num?)?.toInt() ?? 0,
      step: (json['step'] as num?)?.toInt() ?? 5,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'id': id,
      'label': label,
      'icon': icon,
      'iconType': iconType,
      'color': colorHex,
      'action': action,
      'kind': kind,
      'col': col,
      'row': row,
      'colSpan': colSpan,
      'rowSpan': rowSpan,
      'sliderKind': sliderKind,
      'monitorIndex': monitorIndex,
      'step': step,
    };
    if (target != null && target!.isNotEmpty) {
      map['target'] = target;
    }
    return map;
  }

  DeckButton copyWith({
    String? id,
    String? label,
    String? icon,
    String? iconType,
    String? colorHex,
    String? action,
    String? target,
    String? kind,
    int? col,
    int? row,
    int? colSpan,
    int? rowSpan,
    String? sliderKind,
    int? monitorIndex,
    int? step,
  }) {
    return DeckButton(
      id: id ?? this.id,
      label: label ?? this.label,
      icon: icon ?? this.icon,
      iconType: iconType ?? this.iconType,
      colorHex: colorHex ?? this.colorHex,
      action: action ?? this.action,
      target: target ?? this.target,
      kind: kind ?? this.kind,
      col: col ?? this.col,
      row: row ?? this.row,
      colSpan: colSpan ?? this.colSpan,
      rowSpan: rowSpan ?? this.rowSpan,
      sliderKind: sliderKind ?? this.sliderKind,
      monitorIndex: monitorIndex ?? this.monitorIndex,
      step: step ?? this.step,
    );
  }
}

class VolumeState {
  const VolumeState({required this.level, required this.muted});

  final int level;
  final bool muted;

  factory VolumeState.fromJson(Map<String, dynamic> json) {
    return VolumeState(
      level: (json['level'] as num?)?.toInt().clamp(0, 100) ?? 0,
      muted: json['muted'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VolumeState && level == other.level && muted == other.muted;

  @override
  int get hashCode => Object.hash(level, muted);
}

class AudioSessionItem {
  const AudioSessionItem({
    required this.id,
    required this.name,
    required this.volume,
    required this.muted,
  });

  final String id;
  final String name;
  final int volume;
  final bool muted;

  factory AudioSessionItem.fromJson(Map<String, dynamic> json) {
    return AudioSessionItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      volume: (json['volume'] as num?)?.toInt().clamp(0, 100) ?? 0,
      muted: json['muted'] as bool? ?? false,
    );
  }
}

class MonitorItem {
  const MonitorItem({
    required this.id,
    required this.name,
    required this.brightness,
  });

  final int id;
  final String name;
  final int brightness;

  factory MonitorItem.fromJson(Map<String, dynamic> json) {
    return MonitorItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? 'Display',
      brightness: (json['brightness'] as num?)?.toInt().clamp(0, 100) ?? 50,
    );
  }
}

class MixerState {
  const MixerState({
    this.audioSessions = const [],
    this.monitors = const [],
  });

  final List<AudioSessionItem> audioSessions;
  final List<MonitorItem> monitors;

  factory MixerState.fromJson(Map<String, dynamic> json) {
    final rawAudio = json['audioSessions'] as List<dynamic>? ?? const [];
    final rawMonitors = json['monitors'] as List<dynamic>? ?? const [];
    return MixerState(
      audioSessions: rawAudio
          .whereType<Map<String, dynamic>>()
          .map(AudioSessionItem.fromJson)
          .toList(growable: false),
      monitors: rawMonitors
          .whereType<Map<String, dynamic>>()
          .map(MonitorItem.fromJson)
          .toList(growable: false),
    );
  }
}

class ActionCatalogEntry {
  const ActionCatalogEntry({
    required this.action,
    required this.label,
    required this.category,
    required this.needsTarget,
    required this.targetHint,
  });

  final String action;
  final String label;
  final String category;
  final bool needsTarget;
  final String targetHint;

  factory ActionCatalogEntry.fromJson(Map<String, dynamic> json) {
    return ActionCatalogEntry(
      action: json['action'] as String? ?? '',
      label: json['label'] as String? ?? '',
      category: json['category'] as String? ?? 'Other',
      needsTarget: json['needsTarget'] as bool? ?? false,
      targetHint: json['targetHint'] as String? ?? '',
    );
  }
}

class PresetEntry {
  const PresetEntry({
    required this.id,
    required this.label,
    required this.category,
    required this.action,
    this.target,
    required this.icon,
    required this.colorHex,
  });

  final String id;
  final String label;
  final String category;
  final String action;
  final String? target;
  final String icon;
  final String colorHex;

  factory PresetEntry.fromJson(Map<String, dynamic> json) {
    return PresetEntry(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      category: json['category'] as String? ?? 'Other',
      action: json['action'] as String? ?? 'launch_app',
      target: json['target'] as String?,
      icon: json['icon'] as String? ?? 'apps',
      colorHex: json['color'] as String? ?? '#3B82F6',
    );
  }
}

class PcContext {
  const PcContext({this.activeApp = '', this.mode = 'normal'});

  final String activeApp;
  final String mode;

  factory PcContext.fromJson(Map<String, dynamic> json) {
    return PcContext(
      activeApp: json['activeApp'] as String? ?? '',
      mode: json['mode'] as String? ?? 'normal',
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PcContext && activeApp == other.activeApp && mode == other.mode;

  @override
  int get hashCode => Object.hash(activeApp, mode);
}

class DeckSnapshot {
  const DeckSnapshot({
    required this.hostName,
    required this.gridColumns,
    required this.volume,
    required this.buttons,
  });

  final String hostName;
  final int gridColumns;
  final VolumeState volume;
  final List<DeckButton> buttons;

  factory DeckSnapshot.fromJson(Map<String, dynamic> json) {
    final rawButtons = (json['buttons'] as List<dynamic>? ?? const []);
    return DeckSnapshot(
      hostName: json['hostName'] as String? ?? 'Windows Host',
      gridColumns: (json['gridColumns'] as num?)?.toInt().clamp(2, 6) ?? 5,
      volume: VolumeState.fromJson(
        json['volume'] as Map<String, dynamic>? ?? const {},
      ),
      buttons: rawButtons
          .whereType<Map<String, dynamic>>()
          .map(DeckButton.fromJson)
          .toList(growable: false),
    );
  }
}
