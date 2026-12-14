import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/theme/app_theme.dart';

class PomodoroMiniCard extends StatefulWidget {
  const PomodoroMiniCard({
    super.key,
    this.surfaceColor,
    this.borderColor,
    this.accentColor,
    this.textColor,
  });

  final Color? surfaceColor;
  final Color? borderColor;
  final Color? accentColor;
  final Color? textColor;

  @override
  State<PomodoroMiniCard> createState() => _PomodoroMiniCardState();
}

class _PomodoroMiniCardState extends State<PomodoroMiniCard> {
  static const int _focusSeconds = 25 * 60;
  static const int _breakSeconds = 5 * 60;

  final ValueNotifier<int> _remainingSec = ValueNotifier<int>(_focusSeconds);
  Timer? _timer;
  bool _running = false;
  bool _isBreak = false;

  @override
  void dispose() {
    _timer?.cancel();
    _remainingSec.dispose();
    super.dispose();
  }

  void _toggleRun() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_remainingSec.value > 0) {
        _remainingSec.value = _remainingSec.value - 1;
      } else {
        _timer?.cancel();
        setState(() {
          _running = false;
          _isBreak = !_isBreak;
          _remainingSec.value = _isBreak ? _breakSeconds : _focusSeconds;
        });
      }
    });
  }

  void _reset({bool? switchToBreak}) {
    _timer?.cancel();
    setState(() {
      _running = false;
      if (switchToBreak != null) _isBreak = switchToBreak;
      _remainingSec.value = _isBreak ? _breakSeconds : _focusSeconds;
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = _isBreak
        ? AppColors.accentGreen
        : (widget.accentColor ?? AppColors.accentBlue);
    final fg = widget.textColor ?? AppColors.textPrimary;

    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: widget.surfaceColor ?? const Color(0xC80D121B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: widget.borderColor ?? AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => _reset(switchToBreak: !_isBreak),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ValueListenableBuilder<int>(
                      valueListenable: _remainingSec,
                      builder: (context, sec, _) {
                        final m = (sec ~/ 60).toString().padLeft(2, '0');
                        final s = (sec % 60).toString().padLeft(2, '0');
                        return Text(
                          '$m:$s',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'monospace',
                            color: fg,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: _running ? 'Tạm dừng' : 'Bắt đầu',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              onPressed: _toggleRun,
              icon: Icon(
                _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 20,
                color: accent,
              ),
            ),
            IconButton(
              tooltip: 'Đặt lại',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              padding: EdgeInsets.zero,
              onPressed: () => _reset(),
              icon: Icon(Icons.replay_rounded, size: 16, color: fg.withAlpha(180)),
            ),
          ],
        ),
      ),
    );
  }
}
