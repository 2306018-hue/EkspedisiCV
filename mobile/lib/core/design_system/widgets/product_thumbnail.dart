import 'package:flutter/material.dart';

import '../../hardware/product_photo_helper.dart';
import '../app_tokens.dart';

/// Offline-first product photo thumbnail (`48x48`, `8dp` radius by default).
/// Priority: local photo path/data URI -> server image URL -> clean vector icon.
class ProductThumbnail extends StatelessWidget {
  const ProductThumbnail({
    super.key,
    this.imageLocalPath,
    this.imageUrl,
    this.size = 48,
    this.width,
    this.height,
    this.radius = 8,
    this.placeholderLabel,
    this.onTap,
  });

  final String? imageLocalPath;
  final String? imageUrl;
  final double size;
  final double? width;
  final double? height;
  final double radius;
  final String? placeholderLabel;
  final VoidCallback? onTap;

  double get _w => width ?? size;
  double? get _h => width != null ? height : (height ?? size);

  Widget _placeholder() {
    final effectiveHeight = _h ?? size;
    final hasLabel =
        placeholderLabel != null && placeholderLabel!.trim().isNotEmpty;

    return Container(
      width: _w,
      height: effectiveHeight,
      padding: hasLabel ? const EdgeInsets.all(12) : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: AppColors.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: hasLabel
                ? (effectiveHeight * 0.28).clamp(28.0, 48.0)
                : size * 0.48,
            color: AppColors.primary,
          ),
          if (hasLabel) ...[
            const SizedBox(height: 6),
            Text(
              placeholderLabel!,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.3,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNetworkOrFallback() {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return _placeholder();
  }

  @override
  Widget build(BuildContext context) {
    final local = imageLocalPath?.trim();

    Widget content;
    if (local != null && local.isNotEmpty) {
      content = buildLocalProductImage(
        local,
        fit: BoxFit.cover,
        fallback: _buildNetworkOrFallback,
      );
    } else {
      content = _buildNetworkOrFallback();
    }

    final box = Container(
      width: _w,
      height: _h,
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: box,
      );
    }
    return box;
  }
}
