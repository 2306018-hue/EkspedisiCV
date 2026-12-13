import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app_tokens.dart';

enum _WebPreviewDevice { phone, tablet }

/// On native Android, renders full-screen so phones and tablets adapt natively.
/// On Chrome web preview, defaults to a centered 430px phone frame with an
/// external toggle to preview the 840px tablet layout.
class MobileViewportFrame extends StatefulWidget {
  const MobileViewportFrame({super.key, required this.child});

  final Widget child;

  @override
  State<MobileViewportFrame> createState() => _MobileViewportFrameState();
}

class _MobileViewportFrameState extends State<MobileViewportFrame> {
  _WebPreviewDevice _device = _WebPreviewDevice.phone;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return widget.child;
    }

    final windowWidth = MediaQuery.sizeOf(context).width;
    if (windowWidth < 520) {
      return widget.child;
    }

    final maxWidth = _device == _WebPreviewDevice.phone ? 430.0 : 860.0;

    return Material(
      color: AppColors.webBackdrop,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            color: AppColors.surface,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Pratinjau Layar:',
                    style: AppTypography.metadata(context),
                  ),
                  const SizedBox(width: 10),
                  _PreviewChip(
                    label: 'HP (430px)',
                    icon: Icons.smartphone,
                    selected: _device == _WebPreviewDevice.phone,
                    onTap: () =>
                        setState(() => _device = _WebPreviewDevice.phone),
                  ),
                  const SizedBox(width: 8),
                  _PreviewChip(
                    label: 'Tablet (860px)',
                    icon: Icons.tablet_android,
                    selected: _device == _WebPreviewDevice.tablet,
                    onTap: () =>
                        setState(() => _device = _WebPreviewDevice.tablet),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    border: Border.symmetric(
                      vertical: BorderSide(
                        color: AppColors.border.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final mq = MediaQuery.of(context);
                      return MediaQuery(
                        data: mq.copyWith(
                          size: Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          ),
                        ),
                        child: widget.child,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewChip extends StatelessWidget {
  const _PreviewChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryContainer : AppColors.canvas,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
