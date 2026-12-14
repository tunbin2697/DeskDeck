import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';

class AmbientCanvas extends StatefulWidget {
  const AmbientCanvas({super.key, required this.effect});

  final AmbientEffect effect;

  @override
  State<AmbientCanvas> createState() => _AmbientCanvasState();
}

class _Particle {
  const _Particle({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.phase,
  });

  final double x;
  final double y;
  final double size;
  final double speed;
  final double phase;
}

class _AmbientCanvasState extends State<AmbientCanvas>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _progress = ValueNotifier<double>(0.0);
  Ticker? _ticker;
  Duration _lastPaint = Duration.zero;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(42);
    _particles = List<_Particle>.generate(
      30,
      (i) => _Particle(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        size: 1.5 + rng.nextDouble() * 2.4,
        speed: 0.6 + rng.nextDouble() * 1.4,
        phase: rng.nextDouble() * math.pi * 2,
      ),
      growable: false,
    );
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant AmbientCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.effect != widget.effect) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    if (widget.effect == AmbientEffect.none) {
      _ticker?.stop();
      _ticker?.dispose();
      _ticker = null;
      return;
    }
    _ticker ??= createTicker((elapsed) {
      // Throttle ambient canvas repaints to ~20fps to keep Helio G35 cool & smooth
      if (elapsed - _lastPaint < const Duration(milliseconds: 48)) return;
      _lastPaint = elapsed;
      _progress.value = (elapsed.inMilliseconds % 12000) / 12000.0;
    })..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.effect == AmbientEffect.none) {
      return const SizedBox.shrink();
    }
    return RepaintBoundary(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _AmbientPainter(
            effect: widget.effect,
            particles: _particles,
            progress: _progress,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _AmbientPainter extends CustomPainter {
  _AmbientPainter({
    required this.effect,
    required this.particles,
    required this.progress,
  }) : super(repaint: progress);

  final AmbientEffect effect;
  final List<_Particle> particles;
  final ValueNotifier<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    switch (effect) {
      case AmbientEffect.fireflies:
        _paintFireflies(canvas, size, t);
      case AmbientEffect.rain:
        _paintRain(canvas, size, t);
      case AmbientEffect.stars:
        _paintStars(canvas, size, t);
      case AmbientEffect.none:
        break;
    }
  }

  void _paintFireflies(Canvas canvas, Size size, double t) {
    final outerPaint = Paint();
    final corePaint = Paint();
    final twoPi = math.pi * 2;
    const count = 16;

    for (var i = 0; i < count; i++) {
      final p = particles[i];
      final angle = t * twoPi + p.phase;
      final px = ((p.x + math.sin(angle * p.speed) * 0.04) % 1.0) * size.width;
      final py = ((p.y + math.cos(angle * 0.8) * 0.05) % 1.0) * size.height;
      final pulse = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(angle * 2));

      outerPaint.color =
          const Color(0xFFFBBF24).withAlpha((pulse * 55).round());
      corePaint.color =
          const Color(0xFFFEF08A).withAlpha((pulse * 210).round());

      canvas.drawCircle(Offset(px, py), p.size * 2.6, outerPaint);
      canvas.drawCircle(Offset(px, py), p.size * 0.9, corePaint);
    }
  }

  void _paintRain(Canvas canvas, Size size, double t) {
    final paint = Paint()
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF93C5FD).withAlpha(75);

    const count = 26;
    for (var i = 0; i < count; i++) {
      final p = particles[i];
      final fall = (p.y + t * p.speed * 2.5) % 1.0;
      final drift = (p.x + t * p.speed * 0.35) % 1.0;
      final x1 = drift * size.width;
      final y1 = fall * size.height;
      final len = 10.0 + p.size * 3.0;
      canvas.drawLine(Offset(x1, y1), Offset(x1 - 3.5, y1 + len), paint);
    }
  }

  void _paintStars(Canvas canvas, Size size, double t) {
    final starPaint = Paint();
    final twoPi = math.pi * 2;
    const count = 26;

    for (var i = 0; i < count; i++) {
      final p = particles[i];
      final twinkle = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(t * twoPi * 2 + p.phase));
      starPaint.color =
          const Color(0xFFE2E8F0).withAlpha((twinkle * 200).round());
      final cx = p.x * size.width;
      final cy = p.y * size.height * 0.85;
      canvas.drawCircle(Offset(cx, cy), p.size * 0.65, starPaint);
    }

    if (t > 0.12 && t < 0.26) {
      final s = (t - 0.12) / 0.14;
      final sx = size.width * (0.15 + s * 0.45);
      final sy = size.height * (0.12 + s * 0.18);
      final shootPaint = Paint()
        ..color = Color.fromARGB((math.sin(s * math.pi) * 180).round(), 226, 232, 240)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(sx, sy), Offset(sx - 28, sy - 11), shootPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter oldDelegate) {
    return oldDelegate.effect != effect;
  }
}
