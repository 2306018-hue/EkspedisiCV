import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../master_data/domain/master_entities.dart';
import '../../master_data/presentation/master_providers.dart';
import '../../master_data/presentation/product_form_sheet.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/presentation/stock_providers.dart';
import 'store_offer_dialog.dart';

enum _CatalogLoadFilter { all, carriedOnly, notCarriedOnly }

/// Dedicated Product Photo Gallery & Store Offer Tab (`Katalog`).
/// Always accessible to both Bos and Kru even before a trip is created.
class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  _CatalogLoadFilter _loadFilter = _CatalogLoadFilter.all;
  int? _warehouseFilterId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCreateProduct() async {
    await ProductFormSheet.show(
      context,
      initialWarehouseId: _warehouseFilterId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider).value;
    final isBos = session?.isBos ?? false;
    final isPrimaryWriter = session?.isPrimaryWriter ?? true;

    final asyncProducts = ref.watch(productsProvider);
    final warehouses = (ref.watch(warehousesProvider).value ?? const [])
        .where((w) => w.isActive)
        .toList();
    final fleetStocks = ref.watch(fleetStockProvider).value ?? const [];

    final stockByProductId = <int, int>{
      for (final s in fleetStocks) s.productId: s.totalQtyPak,
    };

    final validWhFilter =
        warehouses.any((w) => w.id == _warehouseFilterId)
            ? _warehouseFilterId
            : null;

    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width >= 1000
        ? 4
        : (width >= AppBreakpoints.tablet ? 3 : 2);

    return Column(
      children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) =>
                          setState(() => _query = v.trim().toLowerCase()),
                      decoration: InputDecoration(
                        hintText: 'Cari nama snack, rasa, atau kode...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.clear, size: 18),
                              )
                            : null,
                      ),
                    ),
                  ),
                  if (isBos && isPrimaryWriter) ...[
                    const SizedBox(width: AppSpacing.xs),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _openCreateProduct,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Produk'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppSpacing.controlRadius,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _CatalogFilterChip(
                      label: 'Semua',
                      selected: _loadFilter == _CatalogLoadFilter.all,
                      onTap: () =>
                          setState(() => _loadFilter = _CatalogLoadFilter.all),
                    ),
                    const SizedBox(width: 6),
                    _CatalogFilterChip(
                      label: 'Dibawa di Mobil',
                      selected: _loadFilter == _CatalogLoadFilter.carriedOnly,
                      onTap: () => setState(
                        () => _loadFilter = _CatalogLoadFilter.carriedOnly,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _CatalogFilterChip(
                      label: 'Tidak Dibawa',
                      selected:
                          _loadFilter == _CatalogLoadFilter.notCarriedOnly,
                      onTap: () => setState(
                        () => _loadFilter = _CatalogLoadFilter.notCarriedOnly,
                      ),
                    ),
                    if (warehouses.isNotEmpty) ...[
                      Container(
                        width: 1,
                        height: 22,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        color: AppColors.border,
                      ),
                      _CatalogFilterChip(
                        label: 'Semua Gudang',
                        selected: validWhFilter == null,
                        onTap: () => setState(() => _warehouseFilterId = null),
                      ),
                      for (final w in warehouses) ...[
                        const SizedBox(width: 6),
                        _CatalogFilterChip(
                          label: w.name,
                          selected: validWhFilter == w.id,
                          onTap: () =>
                              setState(() => _warehouseFilterId = w.id),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: asyncProducts.when(
            loading: () => const AppLoadingView(),
            error: (err, _) => AppErrorView(
              message: 'Gagal memuat katalog produk: $err',
              onRetry: () => ref.invalidate(productsProvider),
            ),
            data: (products) {
              final activeProducts =
                  products.where((p) => p.isActive).toList();
              final filtered = activeProducts.where((p) {
                if (validWhFilter != null && p.warehouseId != validWhFilter) {
                  return false;
                }
                final carried =
                    p.id != null ? (stockByProductId[p.id!] ?? 0) : 0;
                if (_loadFilter == _CatalogLoadFilter.carriedOnly &&
                    carried <= 0) {
                  return false;
                }
                if (_loadFilter == _CatalogLoadFilter.notCarriedOnly &&
                    carried > 0) {
                  return false;
                }
                if (_query.isEmpty) return true;
                return p.name.toLowerCase().contains(_query) ||
                    p.code.toLowerCase().contains(_query) ||
                    (p.description ?? '').toLowerCase().contains(_query) ||
                    (p.warehouseName ?? '').toLowerCase().contains(_query);
              }).toList();

              if (filtered.isEmpty) {
                final hasActiveFilter = _query.isNotEmpty ||
                    _loadFilter != _CatalogLoadFilter.all ||
                    validWhFilter != null;
                return EmptyStateView(
                  icon: hasActiveFilter
                      ? Icons.search_off_outlined
                      : Icons.photo_library_outlined,
                  title: hasActiveFilter
                      ? 'Produk Tidak Ditemukan'
                      : 'Katalog Produk Kosong',
                  description: hasActiveFilter
                      ? 'Tidak ada snack yang cocok dengan filter atau kata kunci saat ini.'
                      : 'Belum ada data produk aktif untuk ditawarkan ke warung.',
                  actionLabel: hasActiveFilter
                      ? 'Reset Filter'
                      : (isBos && isPrimaryWriter ? 'Tambah Produk' : null),
                  onAction: hasActiveFilter
                      ? () {
                          _searchCtrl.clear();
                          setState(() {
                            _query = '';
                            _loadFilter = _CatalogLoadFilter.all;
                            _warehouseFilterId = null;
                          });
                        }
                      : (isBos && isPrimaryWriter ? _openCreateProduct : null),
                );
              }

              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  96,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 280,
                ),
                itemCount: filtered.length,
                itemBuilder: (ctx, index) {
                  final prd = filtered[index];
                  final carriedQty =
                      prd.id != null ? (stockByProductId[prd.id!] ?? 0) : 0;
                  return _CatalogProductCard(
                    product: prd,
                    carriedQtyPak: carriedQty,
                    onTap: () => StoreOfferDialog.show(
                      context,
                      code: prd.code,
                      name: prd.name,
                      warehouseName: prd.warehouseName,
                      description: prd.description,
                      pakPerBal: prd.pakPerBal,
                      pakPerDus: prd.pakPerDus,
                      sellPricePak: prd.defaultSellPricePak,
                      imageLocalPath: prd.imageLocalPath,
                      imageUrl: prd.imageUrl,
                      carriedQtyPak: carriedQty,
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CatalogProductCard extends StatelessWidget {
  const _CatalogProductCard({
    required this.product,
    required this.carriedQtyPak,
    required this.onTap,
  });

  final ProductEntity product;
  final int carriedQtyPak;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cleanDesc = product.description?.trim();
    final isCarried = carriedQtyPak > 0;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 118,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProductThumbnail(
                      imageLocalPath: product.imageLocalPath,
                      imageUrl: product.imageUrl,
                      width: double.infinity,
                      height: 118,
                      radius: 0,
                    ),
                    Positioned(
                      top: 6,
                      left: 6,
                      right: 6,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isCarried
                                ? AppColors.success
                                : const Color(0xCC475569),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isCarried
                                ? 'Dibawa: $carriedQtyPak Pak'
                                : 'Tidak Dibawa',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTypography.tabular,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${product.code} • ${product.warehouseName ?? 'Gudang'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (cleanDesc != null && cleanDesc.isNotEmpty)
                            ? cleanDesc
                            : 'Belum ada deskripsi.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.25,
                          fontStyle:
                              (cleanDesc == null || cleanDesc.isEmpty)
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${formatRupiah(product.defaultSellPricePak)} / Pak',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                      Text(
                        '1 Bal (${product.pakPerBal} Pak): ${formatRupiah(product.defaultSellPriceBal)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogFilterChip extends StatelessWidget {
  const _CatalogFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? AppColors.primary : AppColors.textPrimary,
        ),
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primaryContainer,
      backgroundColor: AppColors.surface,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
      ),
      visualDensity: VisualDensity.compact,
      showCheckmark: false,
    );
  }
}
