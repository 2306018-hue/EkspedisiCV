import 'package:flutter/material.dart';

import '../app_tokens.dart';

/// Brand logo for CV Madi Jaya (Leles, Garut).
/// Uses high-resolution PNG assets (`splash_logo.png` for full cards/headers,
/// `app_icon_foreground.png` for compact top bars) with vector fallback.
class MadiJayaLogo extends StatelessWidget {
  const MadiJayaLogo({
    super.key,
    this.size = 44,
    this.inverted = false,
    this.compact = false,
  });

  final double size;
  final bool inverted;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final useCompact = compact || size <= 28;
    final assetPath = useCompact
        ? 'assets/images/app_icon_foreground.png'
        : 'assets/images/splash_logo.png';

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: inverted || !useCompact ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      padding: EdgeInsets.all(useCompact ? 1 : size * 0.06),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => CustomPaint(
          painter: _MadiJayaLogoPainter(inverted: inverted),
        ),
      ),
    );
  }
}

class _MadiJayaLogoPainter extends CustomPainter {
  const _MadiJayaLogoPainter({required this.inverted});

  final bool inverted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final r = Radius.circular(s * 0.24);
    final bgRect = RRect.fromRectAndRadius(Offset.zero & size, r);

    final bgPaint = Paint()
      ..color = inverted ? Colors.white : const Color(0xFF0F4C81);
    canvas.drawRRect(bgRect, bgPaint);

    // Subtle convoy road speed diagonal accent in top-right corner.
    final accentPaint = Paint()
      ..color = AppColors.brandAmber
      ..style = PaintingStyle.fill;
    final stripePath = Path()
      ..moveTo(s * 0.62, 0)
      ..lineTo(s * 0.82, 0)
      ..lineTo(s, s * 0.18)
      ..lineTo(s, s * 0.36)
      ..close();
    canvas.save();
    canvas.clipRRect(bgRect);
    canvas.drawPath(stripePath, accentPaint);
    canvas.restore();

    final fgColor = inverted ? const Color(0xFF0F4C81) : Colors.white;
    final strokePaint = Paint()
      ..color = fgColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.115
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 'M' monogram on left half
    final mPath = Path()
      ..moveTo(s * 0.20, s * 0.72)
      ..lineTo(s * 0.20, s * 0.31)
      ..lineTo(s * 0.36, s * 0.54)
      ..lineTo(s * 0.52, s * 0.31)
      ..lineTo(s * 0.52, s * 0.72);
    canvas.drawPath(mPath, strokePaint);

    // 'J' hook on right half
    final jPath = Path()
      ..moveTo(s * 0.76, s * 0.31)
      ..lineTo(s * 0.76, s * 0.62)
      ..quadraticBezierTo(s * 0.76, s * 0.75, s * 0.64, s * 0.75)
      ..lineTo(s * 0.60, s * 0.75);
    canvas.drawPath(jPath, strokePaint);

    // Amber convoy dot under 'J' top bar
    final dotPaint = Paint()..color = const Color(0xFFD97706);
    canvas.drawCircle(Offset(s * 0.76, s * 0.22), s * 0.055, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _MadiJayaLogoPainter oldDelegate) =>
      oldDelegate.inverted != inverted;
}
