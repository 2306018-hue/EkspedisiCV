import 'package:flutter/material.dart';

import '../app_tokens.dart';

enum QuantityUnit { bal, pak }

/// Thumb-friendly quantity stepper with Bal / Pak segmented unit toggle.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.onValueTap,
    this.unit = QuantityUnit.pak,
    this.onUnitChanged,
    this.min = 0,
    this.max,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final VoidCallback? onValueTap;
  final QuantityUnit unit;
  final ValueChanged<QuantityUnit>? onUnitChanged;
  final int min;
  final int? max;

  @override
  Widget build(BuildContext context) {
    final canDecrement = value > min;
    final canIncrement = max == null || value < max!;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onUnitChanged != null) ...[
          _UnitToggle(unit: unit, onChanged: onUnitChanged!),
          const SizedBox(width: AppSpacing.xs),
        ],
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StepperIconButton(
                icon: Icons.remove,
                enabled: canDecrement,
                onPressed: canDecrement ? () => onChanged(value - 1) : null,
              ),
              InkWell(
                onTap: onValueTap,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '$value',
                    style: AppTypography.numberMedium(
                      context,
                      color: onValueTap != null ? AppColors.primary : null,
                    ),
                  ),
                ),
              ),
              _StepperIconButton(
                icon: Icons.add,
                enabled: canIncrement,
                onPressed: canIncrement ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepperIconButton extends StatelessWidget {
  const _StepperIconButton({
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSpacing.minTouchTarget,
      height: AppSpacing.minTouchTarget,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(
          icon,
          size: 20,
          color: enabled ? AppColors.primary : AppColors.textSecondary.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}

class _UnitToggle extends StatelessWidget {
  const _UnitToggle({required this.unit, required this.onChanged});

  final QuantityUnit unit;
  final ValueChanged<QuantityUnit> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppSpacing.minTouchTarget,
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _UnitChip(
            label: 'Bal',
            selected: unit == QuantityUnit.bal,
            onTap: () => onChanged(QuantityUnit.bal),
          ),
          _UnitChip(
            label: 'Pak',
            selected: unit == QuantityUnit.pak,
            onTap: () => onChanged(QuantityUnit.pak),
          ),
        ],
      ),
    );
  }
}

class _UnitChip extends StatelessWidget {
  const _UnitChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
