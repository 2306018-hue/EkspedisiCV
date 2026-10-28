import 'package:flutter/material.dart';

import '../app_tokens.dart';

enum StatusTone { primary, success, warning, danger, neutral }

/// Compact high-contrast status badge for trip, sync, and invoice states.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
    this.compact = false,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg) = switch (tone) {
      StatusTone.primary => (AppColors.primary, AppColors.primaryContainer),
      StatusTone.success => (AppColors.success, AppColors.successBg),
      StatusTone.warning => (AppColors.warning, AppColors.warningBg),
      StatusTone.danger => (AppColors.danger, AppColors.dangerBg),
      StatusTone.neutral => (AppColors.textSecondary, AppColors.canvas),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 13 : 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11.5 : 12.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
