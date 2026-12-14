import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/models/deck_models.dart';
import 'package:deskdeck_mobile/core/theme/app_theme.dart';

class DeskPetWidget extends StatefulWidget {
  const DeskPetWidget({super.key, this.pcContext});

  final PcContext? pcContext;

  @override
  State<DeskPetWidget> createState() => _DeskPetWidgetState();
}

enum _PetMood { morning, work, evening, sleepy, pcFocus, pcMusic }

class _DeskPetWidgetState extends State<DeskPetWidget>
    with SingleTickerProviderStateMixin {
  static const List<String> _tapLines = [
    'Meow~ ♥',
    'Uống ngụm nước nha!',
    'Nghỉ mắt 20s đi~',
    'Bạn làm tốt lắm!',
    'Purr... ấm áp quá~',
  ];

  late final AnimationController _idleController;
  Timer? _bubbleTimer;
  int _tapCount = 0;
  String? _speechText;
  bool _bouncing = false;

  @override
  void initState() {
    super.initState();
    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _bubbleTimer?.cancel();
    _idleController.dispose();
    super.dispose();
  }

  _PetMood _currentMood(int hour) {
    final mode = widget.pcContext?.mode ?? 'normal';
    if (mode == 'focus') return _PetMood.pcFocus;
    if (mode == 'music') return _PetMood.pcMusic;
    if (hour >= 6 && hour <= 10) return _PetMood.morning;
    if (hour >= 11 && hour <= 17) return _PetMood.work;
    if (hour >= 18 && hour <= 21) return _PetMood.evening;
    return _PetMood.sleepy;
  }

  String _moodLine(_PetMood mood) {
    switch (mood) {
      case _PetMood.pcFocus:
        return 'Đang focus cùng bạn~';
      case _PetMood.pcMusic:
        return 'Chill theo nhạc nào ♪';
      case _PetMood.morning:
        return 'Chào buổi sáng!';
      case _PetMood.work:
        return 'Cùng làm việc nào~';
      case _PetMood.evening:
        return 'Thư giãn thôi nào';
      case _PetMood.sleepy:
        return 'Ngủ ngon nhé... zZz';
    }
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    _bubbleTimer?.cancel();
    setState(() {
      _bouncing = true;
      _speechText = _tapLines[_tapCount % _tapLines.length];
      _tapCount++;
    });
    Future<void>.delayed(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => _bouncing = false);
    });
    _bubbleTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) setState(() => _speechText = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mood = _currentMood(DateTime.now().hour);
    final caption = _speechText ?? _moodLine(mood);

    return RepaintBoundary(
      child: GestureDetector(
        onTap: _handleTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xC80D121B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: _bouncing ? 1.12 : 1.0,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutBack,
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: CustomPaint(
                    painter: _CozyCatPainter(
                      mood: mood,
                      animation: _idleController,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bgElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Mochi • chạm để vuốt',
                      style: TextStyle(
                        fontSize: 10.5,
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

class _CozyCatPainter extends CustomPainter {
  _CozyCatPainter({required this.mood, required this.animation})
      : super(repaint: animation);

  final _PetMood mood;
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final bob = math.sin(t * math.pi * 2) * 1.6;
    final tailWag = math.sin(t * math.pi * 4) * 5.0;
    final isBlinking = t > 0.90 && t < 0.95;

    final bodyPaint = Paint()..color = const Color(0xFFFDE68A);
    final earInnerPaint = Paint()..color = const Color(0xFFFCA5A5);
    final linePaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final blushPaint = Paint()..color = const Color(0x99FB7185);

    final cx = size.width * 0.48;
    final cy = size.height * 0.56 + bob;

    final tailPath = Path()
      ..moveTo(cx + 15, cy + 12)
      ..quadraticBezierTo(cx + 27, cy + 4 + tailWag, cx + 24, cy - 6 + tailWag);
    canvas.drawPath(
      tailPath,
      Paint()
        ..color = const Color(0xFFF59E0B)
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    final leftEar = Path()
      ..moveTo(cx - 15, cy - 8)
      ..lineTo(cx - 18, cy - 22)
      ..lineTo(cx - 5, cy - 14)
      ..close();
    final rightEar = Path()
      ..moveTo(cx + 15, cy - 8)
      ..lineTo(cx + 18, cy - 22)
      ..lineTo(cx + 5, cy - 14)
      ..close();
    canvas.drawPath(leftEar, bodyPaint);
    canvas.drawPath(rightEar, bodyPaint);

    canvas.drawCircle(Offset(cx - 13, cy - 15), 2.5, earInnerPaint);
    canvas.drawCircle(Offset(cx + 13, cy - 15), 2.5, earInnerPaint);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy + 2), width: 36, height: 31),
      bodyPaint,
    );

    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - 10, cy + 4), width: 6, height: 3.5),
      blushPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 10, cy + 4), width: 6, height: 3.5),
      blushPaint,
    );

    if (mood == _PetMood.sleepy || isBlinking) {
      canvas.drawLine(Offset(cx - 9, cy - 1), Offset(cx - 4, cy - 1), linePaint);
      canvas.drawLine(Offset(cx + 4, cy - 1), Offset(cx + 9, cy - 1), linePaint);
    } else {
      final eyePaint = Paint()..color = const Color(0xFF1E293B);
      canvas.drawCircle(Offset(cx - 6.5, cy - 1), 2.2, eyePaint);
      canvas.drawCircle(Offset(cx + 6.5, cy - 1), 2.2, eyePaint);
      if (mood == _PetMood.pcFocus) {
        canvas.drawRect(Rect.fromCenter(center: Offset(cx - 6.5, cy - 1), width: 9, height: 6), linePaint);
        canvas.drawRect(Rect.fromCenter(center: Offset(cx + 6.5, cy - 1), width: 9, height: 6), linePaint);
        canvas.drawLine(Offset(cx - 2, cy - 1), Offset(cx + 2, cy - 1), linePaint);
      }
    }

    final mouth = Path()
      ..moveTo(cx - 4, cy + 4)
      ..quadraticBezierTo(cx - 2, cy + 6.5, cx, cy + 4)
      ..quadraticBezierTo(cx + 2, cy + 6.5, cx + 4, cy + 4);
    canvas.drawPath(mouth, linePaint);

    if (mood == _PetMood.morning) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx + 11, cy + 6, 8, 8),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFF38BDF8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CozyCatPainter oldDelegate) {
    return oldDelegate.mood != mood;
  }
}
