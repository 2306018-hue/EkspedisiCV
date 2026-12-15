import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../domain/master_entities.dart';
import 'master_providers.dart';
import 'product_form_sheet.dart';

/// Searchable product picker sheet prioritizing products belonging to
/// [preferredWarehouseId] with a toggle to show products across all warehouses
/// and an optional Bos-only "+ Tambah Produk Baru" action.
class SearchableProductPickerSheet extends ConsumerStatefulWidget {
  const SearchableProductPickerSheet({
    super.key,
    this.selectedProductId,
    this.preferredWarehouseId,
    this.allowCreateNew = false,
    this.initialCreateName,
    this.initialCreateModalPak,
  });

  final int? selectedProductId;
  final int? preferredWarehouseId;
  final bool allowCreateNew;
  final String? initialCreateName;
  final int? initialCreateModalPak;

  static Future<ProductEntity?> show(
    BuildContext context, {
    int? selectedProductId,
    int? preferredWarehouseId,
    bool allowCreateNew = false,
    String? initialCreateName,
    int? initialCreateModalPak,
  }) {
    final isTablet = MediaQuery.sizeOf(context).width >= AppBreakpoints.tablet;
    if (isTablet) {
      return showDialog<ProductEntity>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: AppColors.surface,
          insetPadding: const EdgeInsets.all(AppSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
            child: SearchableProductPickerSheet(
              selectedProductId: selectedProductId,
              preferredWarehouseId: preferredWarehouseId,
              allowCreateNew: allowCreateNew,
              initialCreateName: initialCreateName,
              initialCreateModalPak: initialCreateModalPak,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<ProductEntity>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.88,
        child: SearchableProductPickerSheet(
          selectedProductId: selectedProductId,
          preferredWarehouseId: preferredWarehouseId,
          allowCreateNew: allowCreateNew,
          initialCreateName: initialCreateName,
          initialCreateModalPak: initialCreateModalPak,
        ),
      ),
    );
  }

  @override
  ConsumerState<SearchableProductPickerSheet> createState() =>
      _SearchableProductPickerSheetState();
}

class _SearchableProductPickerSheetState
    extends ConsumerState<SearchableProductPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  bool _showAllWarehouses = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _createNewProduct() async {
    final created = await ProductFormSheet.show(
      context,
      initialWarehouseId: widget.preferredWarehouseId,
      initialName: widget.initialCreateName,
      initialModalPak: widget.initialCreateModalPak,
      isQuickCreate: true,
    );
    if (created != null && mounted) {
      Navigator.of(context).pop(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncProducts = ref.watch(productsProvider);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: SheetHeader(
              title: 'Pilih Produk',
              subtitle: widget.preferredWarehouseId != null
                  ? 'Produk gudang terpilih ditampilkan paling atas'
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Cari nama atau kode produk...',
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
                if (widget.preferredWarehouseId != null)
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _showAllWarehouses,
                    onChanged: (v) => setState(() => _showAllWarehouses = v),
                    title: const Text(
                      'Tampilkan produk semua gudang',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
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
                message: 'Gagal memuat produk: $err',
                onRetry: () => ref.invalidate(productsProvider),
              ),
              data: (allProducts) {
                final active = allProducts.where((p) => p.isActive).toList();
                final preferred = widget.preferredWarehouseId;

                final baseList = (!_showAllWarehouses && preferred != null)
                    ? active.where((p) => p.warehouseId == preferred).toList()
                    : List<ProductEntity>.from(active);

                if (preferred != null && _showAllWarehouses) {
                  baseList.sort((a, b) {
                    final aPref = a.warehouseId == preferred ? 0 : 1;
                    final bPref = b.warehouseId == preferred ? 0 : 1;
                    if (aPref != bPref) return aPref.compareTo(bPref);
                    return a.name.compareTo(b.name);
                  });
                }

                final filtered = baseList.where((p) {
                  if (_query.isEmpty) return true;
                  return p.name.toLowerCase().contains(_query) ||
                      p.code.toLowerCase().contains(_query) ||
                      (p.warehouseName ?? '').toLowerCase().contains(_query);
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    title: 'Produk Tidak Ditemukan',
                    description: (!_showAllWarehouses && preferred != null)
                        ? 'Tidak ada produk cocok di gudang ini. Aktifkan semua gudang atau buat produk baru.'
                        : 'Ubah kata kunci pencarian atau buat produk baru.',
                    actionLabel: (!_showAllWarehouses && preferred != null)
                        ? 'Tampilkan Semua Gudang'
                        : null,
                    onAction: (!_showAllWarehouses && preferred != null)
                        ? () => setState(() => _showAllWarehouses = true)
                        : null,
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, index) {
                    final prd = filtered[index];
                    final isSelected = prd.id == widget.selectedProductId;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      selected: isSelected,
                      selectedTileColor: AppColors.primaryContainer.withValues(
                        alpha: 0.45,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      leading: ProductThumbnail(
                        imageLocalPath: prd.imageLocalPath,
                        imageUrl: prd.imageUrl,
                        size: 44,
                        radius: 8,
                      ),
                      title: Text(
                        prd.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '${prd.code} • ${prd.warehouseName ?? '-'} • 1 Bal = ${prd.pakPerBal} Pak',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.metadata(ctx),
                      ),
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle,
                              color: AppColors.primary,
                            )
                          : const Icon(
                              Icons.chevron_right,
                              color: AppColors.textSecondary,
                            ),
                      onTap: () => Navigator.of(context).pop(prd),
                    );
                  },
                );
              },
            ),
          ),
          if (widget.allowCreateNew)
            Container(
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
                child: AppButton(
                  label: '+ Tambah Produk Baru',
                  icon: Icons.add_box_outlined,
                  onPressed: _createNewProduct,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
