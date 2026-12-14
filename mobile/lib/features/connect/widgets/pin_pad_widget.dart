import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/theme/app_theme.dart';

class PinPadWidget extends StatelessWidget {
  const PinPadWidget({
    super.key,
    required this.pin,
    required this.enabled,
    required this.onChanged,
    required this.onCompleted,
    this.compact = false,
  });

  final String pin;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final VoidCallback onCompleted;
  final bool compact;

  void _tapDigit(String digit) {
    if (!enabled || pin.length >= 6) return;
    HapticFeedback.selectionClick();
    final next = '$pin$digit';
    onChanged(next);
    if (next.length == 6) {
      onCompleted();
    }
  }

  void _backspace() {
    if (!enabled || pin.isEmpty) return;
    HapticFeedback.selectionClick();
    onChanged(pin.substring(0, pin.length - 1));
  }

  void _clear() {
    if (!enabled || pin.isEmpty) return;
    HapticFeedback.selectionClick();
    onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final pinRow = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(6, (i) {
        final hasDigit = i < pin.length;
        final isCurrent = i == pin.length && enabled;
        return Expanded(
          child: Container(
            height: compact ? 34 : 44,
            margin: const EdgeInsets.symmetric(horizontal: 2.5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.bgElevated,
              borderRadius: BorderRadius.circular(compact ? 8 : 10),
              border: Border.all(
                color: isCurrent
                    ? AppColors.accentBlue
                    : (hasDigit ? AppColors.accentGreen : AppColors.border),
                width: isCurrent ? 1.8 : 1,
              ),
            ),
            child: Text(
              hasDigit ? pin[i] : '•',
              style: TextStyle(
                fontSize: compact ? 16 : 20,
                fontWeight: FontWeight.w700,
                color: hasDigit
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ),
        );
      }),
    );

    final bottomRow = Row(
      children: [
        Expanded(
          child: _KeyButton(
            label: 'Xóa',
            isAction: true,
            compact: compact,
            enabled: enabled && pin.isNotEmpty,
            onTap: _clear,
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: _KeyButton(
            label: '0',
            compact: compact,
            enabled: enabled,
            onTap: () => _tapDigit('0'),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: _KeyButton(
            icon: Icons.backspace_outlined,
            isAction: true,
            compact: compact,
            enabled: enabled && pin.isNotEmpty,
            onTap: _backspace,
          ),
        ),
      ],
    );

    if (compact) {
      return RepaintBoundary(
        child: Column(
          children: [
            pinRow,
            const SizedBox(height: 6),
            Expanded(child: _buildKeyRow(['1', '2', '3'])),
            const SizedBox(height: 4),
            Expanded(child: _buildKeyRow(['4', '5', '6'])),
            const SizedBox(height: 4),
            Expanded(child: _buildKeyRow(['7', '8', '9'])),
            const SizedBox(height: 4),
            Expanded(child: bottomRow),
          ],
        ),
      );
    }

    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.bgSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Nhập mã PIN 6 số trên PC',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            pinRow,
            const SizedBox(height: 12),
            _buildKeyRow(['1', '2', '3']),
            const SizedBox(height: 6),
            _buildKeyRow(['4', '5', '6']),
            const SizedBox(height: 6),
            _buildKeyRow(['7', '8', '9']),
            const SizedBox(height: 6),
            bottomRow,
          ],
        ),
      ),
    );
  }

  Widget _buildKeyRow(List<String> digits) {
    return Row(
      crossAxisAlignment:
          compact ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < digits.length; i++) ...[
          if (i > 0) SizedBox(width: compact ? 5 : 6),
          Expanded(
            child: _KeyButton(
              label: digits[i],
              compact: compact,
              enabled: enabled,
              onTap: () => _tapDigit(digits[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({
    this.label,
    this.icon,
    this.isAction = false,
    this.compact = false,
    required this.enabled,
    required this.onTap,
  });

  final String? label;
  final IconData? icon;
  final bool isAction;
  final bool compact;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isAction ? AppColors.bgBase : AppColors.bgElevated,
      borderRadius: BorderRadius.circular(compact ? 8 : 10),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(compact ? 8 : 10),
        child: Container(
          height: compact ? double.infinity : 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(compact ? 8 : 10),
            border: Border.all(color: AppColors.border),
          ),
          child: icon != null
              ? Icon(
                  icon,
                  size: compact ? 16 : 18,
                  color: enabled ? AppColors.textPrimary : AppColors.textSecondary,
                )
              : Text(
                  label ?? '',
                  style: TextStyle(
                    fontSize: isAction ? (compact ? 11.5 : 12.5) : (compact ? 15 : 17),
                    fontWeight: FontWeight.w700,
                    color: isAction
                        ? AppColors.textSecondary
                        : (enabled
                            ? AppColors.textPrimary
                            : AppColors.textSecondary),
                  ),
                ),
        ),
      ),
    );
  }
}
