import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../shell/app_session_provider.dart';
import '../domain/master_entities.dart';
import 'master_providers.dart';
import 'product_form_sheet.dart';
import 'widgets/master_search_filter_bar.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String _query = '';
  MasterStatusFilter _statusFilter = MasterStatusFilter.all;

  Future<void> _openForm([ProductEntity? existing]) async {
    await ProductFormSheet.show(context, existing: existing);
  }

  @override
  Widget build(BuildContext context) {
    final asyncProducts = ref.watch(productsProvider);
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text(
          'Produk Snack',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: Column(
        children: [
          MasterSearchFilterBar(
            hintText: 'Cari kode, nama produk, atau gudang...',
            onQueryChanged: (v) => setState(() => _query = v),
            statusFilter: _statusFilter,
            onStatusChanged: (f) => setState(() => _statusFilter = f),
            isPrimaryWriter: isPrimaryWriter,
          ),
          const Divider(height: 1),
          Expanded(
            child: asyncProducts.when(
              loading: () => const AppLoadingView(),
              error: (err, _) => AppErrorView(
                message: 'Gagal memuat produk: $err',
                onRetry: () => ref.invalidate(productsProvider),
              ),
              data: (items) {
                final filtered = items.where((p) {
                  if (!matchesMasterStatusFilter(p.isActive, _statusFilter)) {
                    return false;
                  }
                  if (_query.isEmpty) return true;
                  return p.name.toLowerCase().contains(_query) ||
                      p.code.toLowerCase().contains(_query) ||
                      (p.warehouseName ?? '').toLowerCase().contains(_query);
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    title: 'Produk Tidak Ditemukan',
                    description:
                        'Ubah kata kunci/filter atau tambahkan produk snack baru.',
                  );
                }

                return ResponsiveContent(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      ResponsiveGrid(
                        children: [
                          for (final prd in filtered)
                            AppCard(
                              onTap: () => _openForm(prd),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ProductThumbnail(
                                        imageLocalPath: prd.imageLocalPath,
                                        imageUrl: prd.imageUrl,
                                        size: 52,
                                        radius: 8,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                StatusPill(
                                                  label: prd.code,
                                                  tone: StatusTone.primary,
                                                  compact: true,
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    prd.warehouseName ??
                                                        'Tanpa Gudang',
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTypography
                                                        .metadata(context),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                StatusPill(
                                                  label: prd.isActive
                                                      ? 'Aktif'
                                                      : 'Nonaktif',
                                                  tone: prd.isActive
                                                      ? StatusTone.success
                                                      : StatusTone.neutral,
                                                  compact: true,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(
                                              height: AppSpacing.xs,
                                            ),
                                            Text(
                                              prd.name,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '1 Bal = ${prd.pakPerBal} Pak'
                                              '${prd.pakPerDus != null ? " • 1 Dus = ${prd.pakPerDus} Pak" : ""}',
                                              style: AppTypography.metadata(
                                                context,
                                              ).copyWith(
                                                fontFeatures:
                                                    AppTypography.tabular,
                                              ),
                                            ),
                                            if (prd.description != null &&
                                                prd.description!
                                                    .trim()
                                                    .isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                prd.description!.trim(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.metadata(
                                                  context,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 18),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Harga Jual / Pak',
                                            style:
                                                AppTypography.metadata(context),
                                          ),
                                          MoneyText(
                                            amount: prd.defaultSellPricePak,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '1 Bal = ${formatRupiah(prd.defaultSellPriceBal)}',
                                            style:
                                                AppTypography.metadata(context)
                                                    .copyWith(
                                                      fontFeatures:
                                                          AppTypography.tabular,
                                                    ),
                                          ),
                                        ],
                                      ),
                                      if (prd.defaultModalPak != null)
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              'Modal / Pak',
                                              style: AppTypography.metadata(
                                                context,
                                              ),
                                            ),
                                            MoneyText(
                                              amount: prd.defaultModalPak!,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '1 Bal = ${formatRupiah(prd.defaultModalPak! * prd.pakPerBal)}',
                                              style:
                                                  AppTypography.metadata(
                                                    context,
                                                  ).copyWith(
                                                    fontFeatures:
                                                        AppTypography.tabular,
                                                  ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: ResponsiveContent(
        child: StickyBottomBar(
          primaryLabel:
              isPrimaryWriter ? 'Tambah Produk' : 'Mode Lihat (Terkunci)',
          primaryIcon: isPrimaryWriter ? Icons.add : Icons.lock_outline,
          onPressed: isPrimaryWriter ? () => _openForm() : null,
        ),
      ),
    );
  }
}
