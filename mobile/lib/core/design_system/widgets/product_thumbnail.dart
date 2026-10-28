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
    this.radius = 8,
    this.onTap,
  });

  final String? imageLocalPath;
  final String? imageUrl;
  final double size;
  final double radius;
  final VoidCallback? onTap;

  Widget _placeholder() {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(
        Icons.inventory_2_outlined,
        size: size * 0.48,
        color: AppColors.primary,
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
      width: size,
      height: size,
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
