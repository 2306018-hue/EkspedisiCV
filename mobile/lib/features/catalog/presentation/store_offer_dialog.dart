import 'package:flutter/material.dart';

import '../../../core/design_system/design_system.dart';
import '../../stock/domain/stock_entities.dart';

/// Customer-facing Product Offer View.
/// Strictly NEVER includes modal/HPP, profit, or Bos internal controls — safe to
/// show directly to store owners by both Kru and Bos.
class StoreOfferDialog extends StatelessWidget {
  const StoreOfferDialog({
    super.key,
    required this.code,
    required this.name,
    this.warehouseName,
    this.description,
    required this.pakPerBal,
    this.pakPerDus,
    required this.sellPricePak,
    this.imageLocalPath,
    this.imageUrl,
    this.carriedQtyPak = 0,
  });

  final String code;
  final String name;
  final String? warehouseName;
  final String? description;
  final int pakPerBal;
  final int? pakPerDus;
  final int sellPricePak;
  final String? imageLocalPath;
  final String? imageUrl;
  final int carriedQtyPak;

  static Future<void> show(
    BuildContext context, {
    required String code,
    required String name,
    String? warehouseName,
    String? description,
    required int pakPerBal,
    int? pakPerDus,
    required int sellPricePak,
    String? imageLocalPath,
    String? imageUrl,
    int carriedQtyPak = 0,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => StoreOfferDialog(
        code: code,
        name: name,
        warehouseName: warehouseName,
        description: description,
        pakPerBal: pakPerBal,
        pakPerDus: pakPerDus,
        sellPricePak: sellPricePak,
        imageLocalPath: imageLocalPath,
        imageUrl: imageUrl,
        carriedQtyPak: carriedQtyPak,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sellPriceBal = sellPricePak * pakPerBal;
    final cleanDesc = description?.trim();
    final hasPhoto = (imageLocalPath?.trim().isNotEmpty ?? false) ||
        (imageUrl?.trim().isNotEmpty ?? false);

    return Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const StatusPill(
                    label: 'Mode Penawaran Toko',
                    tone: StatusTone.primary,
                    compact: true,
                    icon: Icons.storefront_outlined,
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 3.5,
                  child: ProductThumbnail(
                    imageLocalPath: imageLocalPath,
                    imageUrl: imageUrl,
                    width: double.infinity,
                    height: 220,
                    radius: 14,
                    placeholderLabel: 'Belum ada foto kemasan produk',
                  ),
                ),
              ),
              if (hasPhoto) ...[
                const SizedBox(height: 4),
                Text(
                  'Cubit atau geser foto untuk memperbesar tampilan kemasan',
                  textAlign: TextAlign.center,
                  style: AppTypography.metadata(context),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  StatusPill(
                    label: code,
                    tone: StatusTone.neutral,
                    compact: true,
                  ),
                  StatusPill(
                    label: carriedQtyPak > 0
                        ? 'Dibawa di Mobil: ${formatPakWithBal(carriedQtyPak, pakPerBal)}'
                        : 'Tidak Dibawa Hari Ini',
                    tone: carriedQtyPak > 0
                        ? StatusTone.success
                        : StatusTone.neutral,
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (warehouseName != null && warehouseName!.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Asal: ${warehouseName!.trim()}',
                  textAlign: TextAlign.center,
                  style: AppTypography.metadata(context),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(
                    AppSpacing.controlRadius,
                  ),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'Harga Jual / Pak',
                      style: AppTypography.metadata(context),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatRupiah(sellPricePak),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        fontFeatures: AppTypography.tabular,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '1 Bal ($pakPerBal Pak) = ${formatRupiah(sellPriceBal)}'
                      '${pakPerDus != null ? ' • 1 Dus = $pakPerDus Pak' : ''}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTypography.tabular,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Deskripsi Makanan & Kemasan',
                      style: AppTypography.metadata(context).copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (cleanDesc != null && cleanDesc.isNotEmpty)
                          ? cleanDesc
                          : 'Belum ada deskripsi produk.',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        fontStyle: (cleanDesc == null || cleanDesc.isEmpty)
                            ? FontStyle.italic
                            : FontStyle.normal,
                        color: (cleanDesc != null && cleanDesc.isNotEmpty)
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Tutup Pratinjau',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
