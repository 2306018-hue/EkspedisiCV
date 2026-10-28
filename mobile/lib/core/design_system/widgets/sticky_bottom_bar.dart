import 'package:flutter/material.dart';

import '../app_tokens.dart';
import 'app_button.dart';

/// Sticky bottom action bar with optional running summary (e.g. cart count/total).
/// Keeps primary CTA visible and reachable on both phones and tablets.
class StickyBottomBar extends StatelessWidget {
  const StickyBottomBar({
    super.key,
    required this.primaryLabel,
    required this.onPressed,
    this.primaryIcon,
    this.isLoading = false,
    this.summaryLeft,
    this.summaryRight,
  });

  final String primaryLabel;
  final VoidCallback? onPressed;
  final IconData? primaryIcon;
  final bool isLoading;
  final String? summaryLeft;
  final String? summaryRight;

  @override
  Widget build(BuildContext context) {
    final hasSummary = summaryLeft != null || summaryRight != null;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasSummary) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (summaryLeft != null)
                    Expanded(
                      child: Text(
                        summaryLeft!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.metadata(context),
                      ),
                    ),
                  if (summaryLeft != null && summaryRight != null)
                    const SizedBox(width: 8),
                  if (summaryRight != null)
                    Text(
                      summaryRight!,
                      style: AppTypography.numberMedium(
                        context,
                        color: AppColors.primary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            AppButton(
              label: primaryLabel,
              icon: primaryIcon,
              isLoading: isLoading,
              onPressed: onPressed,
            ),
          ],
        ),
      ),
    );
  }
}
