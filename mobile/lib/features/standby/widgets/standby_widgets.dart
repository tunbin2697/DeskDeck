import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';

export 'package:deskdeck_mobile/features/standby/widgets/pomodoro_card.dart';

BoxDecoration standbyCardDecoration({Color? surface, Color? border}) {
  return BoxDecoration(
    color: surface ?? const Color(0xC80D121B),
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: border ?? AppColors.border),
  );
}

class DeskClockWidget extends StatefulWidget {
  const DeskClockWidget({
    super.key,
    required this.style,
    this.compact = false,
    this.textColor,
    this.accentColor,
    this.surfaceColor,
    this.borderColor,
    this.fontStyle = 'sans',
  });

  final ClockStyle style;
  final bool compact;
  final Color? textColor;
  final Color? accentColor;
  final Color? surfaceColor;
  final Color? borderColor;
  final String fontStyle;

  @override
  State<DeskClockWidget> createState() => _DeskClockWidgetState();
}

class _DeskClockWidgetState extends State<DeskClockWidget> {
  final ValueNotifier<DateTime> _now = ValueNotifier<DateTime>(DateTime.now());
  Timer? _timer;

  static const List<String> _weekdaysVi = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ Nhật',
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _now.value = DateTime.now();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _now.dispose();
    super.dispose();
  }

  String _formatDateVi(DateTime dt) {
    final wd = _weekdaysVi[(dt.weekday - 1).clamp(0, 6)];
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    return '$wd, $dd/$mm/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<DateTime>(
        valueListenable: _now,
        builder: (context, dt, _) {
          final hh = dt.hour.toString().padLeft(2, '0');
          final mm = dt.minute.toString().padLeft(2, '0');
          final ss = dt.second.toString().padLeft(2, '0');
          final dateLabel = _formatDateVi(dt);
          final fontSize = widget.compact ? 52.0 : 66.0;
          final fg = widget.textColor ?? AppColors.textPrimary;
          final ac = widget.accentColor ??
              (widget.style == ClockStyle.cozy
                  ? AppColors.accentAmber
                  : AppColors.accentBlue);
          final fontFamily = widget.fontStyle == 'mono'
              ? 'monospace'
              : (widget.fontStyle == 'serif' ? 'serif' : null);

          if (widget.style == ClockStyle.retro) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FlipBox(
                      text: hh,
                      fontSize: fontSize * 0.82,
                      textColor: fg,
                      surface: widget.surfaceColor,
                      border: widget.borderColor,
                      fontFamily: fontFamily,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        ':',
                        style: TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.w700,
                          color: ac,
                        ),
                      ),
                    ),
                    _FlipBox(
                      text: mm,
                      fontSize: fontSize * 0.82,
                      textColor: fg,
                      surface: widget.surfaceColor,
                      border: widget.borderColor,
                      fontFamily: fontFamily,
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: widget.surfaceColor ?? const Color(0xC8141923),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: widget.borderColor ?? AppColors.border),
                      ),
                      child: Text(
                        ss,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          fontFamily: fontFamily,
                          color: ac,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  dateLabel,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    fontFamily: fontFamily,
                    color: fg.withAlpha(210),
                  ),
                ),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    hh,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -2,
                      height: 1.0,
                      fontFamily: fontFamily,
                      color: fg,
                    ),
                  ),
                  Text(
                    ':',
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                      color: ac,
                    ),
                  ),
                  Text(
                    mm,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -2,
                      height: 1.0,
                      fontFamily: fontFamily,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    ss,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      fontFamily: fontFamily,
                      color: ac,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: widget.surfaceColor ?? const Color(0x990D121B),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: widget.borderColor ?? AppColors.border),
                ),
                child: Text(
                  dateLabel,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    fontFamily: fontFamily,
                    color: fg,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FlipBox extends StatelessWidget {
  const _FlipBox({
    required this.text,
    required this.fontSize,
    required this.textColor,
    this.surface,
    this.border,
    this.fontFamily,
  });

  final String text;
  final double fontSize;
  final Color textColor;
  final Color? surface;
  final Color? border;
  final String? fontFamily;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: surface ?? const Color(0xDC111722),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border ?? AppColors.border),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.05,
          fontFamily: fontFamily,
          color: textColor,
        ),
      ),
    );
  }
}

class WeatherMiniCard extends StatelessWidget {
  const WeatherMiniCard({
    super.key,
    required this.weather,
    required this.cityName,
    required this.loading,
    required this.onTapCity,
  });

  final WeatherSnapshot? weather;
  final String cityName;
  final bool loading;
  final VoidCallback onTapCity;

  @override
  Widget build(BuildContext context) {
    final snap = weather;
    final desc = snap != null
        ? describeWeather(snap.weatherCode, snap.isDay)
        : ('Đang tải...', Icons.cloud_queue_rounded, AppColors.accentBlue);

    return RepaintBoundary(
      child: InkWell(
        onTap: onTapCity,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: standbyCardDecoration(),
          child: Row(
            children: [
              Icon(desc.$2, color: desc.$3, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      snap != null
                          ? '${snap.tempC.round()}°C • ${desc.$1}'
                          : (loading ? 'Đang cập nhật...' : 'Chưa có mạng'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      snap != null
                          ? '$cityName • Ẩm ${snap.humidity}%'
                          : '$cityName • chạm để đổi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QuoteMiniCard extends StatelessWidget {
  const QuoteMiniCard({
    super.key,
    required this.quote,
    required this.onNextQuote,
  });

  final DailyQuote quote;
  final VoidCallback onNextQuote;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: InkWell(
        onTap: onNextQuote,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: standbyCardDecoration(),
          child: Row(
            children: [
              const Icon(
                Icons.format_quote_rounded,
                color: AppColors.accentAmber,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      quote.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (quote.author.isNotEmpty)
                      Text(
                        '— ${quote.author}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
