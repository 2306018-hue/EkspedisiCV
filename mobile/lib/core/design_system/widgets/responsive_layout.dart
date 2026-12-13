import 'package:flutter/material.dart';

import '../app_tokens.dart';

abstract final class AppBreakpoints {
  static const double tablet = 600;
  static const double wideTablet = 840;
  static const double maxContentWidth = 960;
}

bool isTabletLayout(BuildContext context) {
  return MediaQuery.sizeOf(context).width >= AppBreakpoints.tablet;
}

bool isWideTabletLayout(BuildContext context) {
  return MediaQuery.sizeOf(context).width >= AppBreakpoints.wideTablet;
}

/// Constrains ultra-wide tablet screens to a comfortable readable width
/// while keeping phones edge-to-edge with standard padding.
/// Uses `heightFactor: 1.0` so Scaffold bottomNavigationBar shrinks cleanly to
/// child height without expanding vertically.
class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = AppBreakpoints.maxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Renders 1 column on phones (<600dp) and 2 balanced equal-height columns on tablets (>=600dp).
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.spacing = AppSpacing.md,
  });

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useTwoColumns = constraints.maxWidth >= AppBreakpoints.tablet;
        if (!useTwoColumns) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: spacing),
                children[i],
              ],
            ],
          );
        }

        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += 2) {
          final first = children[i];
          final second = i + 1 < children.length ? children[i + 1] : null;
          if (i > 0) {
            rows.add(SizedBox(height: spacing));
          }
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: first),
                  SizedBox(width: spacing),
                  Expanded(child: second ?? const SizedBox.shrink()),
                ],
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}
