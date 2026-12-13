import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/router/app_router.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/domain/stock_entities.dart';
import '../domain/pos_entities.dart';
import 'pos_providers.dart';

class PosStep2Catalog extends ConsumerStatefulWidget {
  const PosStep2Catalog({super.key, required this.tripId});

  final int tripId;

  @override
  ConsumerState<PosStep2Catalog> createState() => _PosStep2CatalogState();
}

class _PosStep2CatalogState extends ConsumerState<PosStep2Catalog> {
  String _query = '';
  bool _onlySpecialPrice = false;
  final Map<int, QuantityUnit> _unitByProduct = {};

  Future<void> _openQuickQtyDialog(
    BuildContext context,
    PosCatalogItem item,
    PosCartLine? existing,
  ) async {
    final balCtrl = TextEditingController(text: '${existing?.qtyBal ?? 0}');
    final pakCtrl =
        TextEditingController(text: '${existing?.qtyPakRemainder ?? 0}');
    String? error;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final bal = int.tryParse(balCtrl.text.trim()) ?? 0;
          final pak = int.tryParse(pakCtrl.text.trim()) ?? 0;
          final totalPak = (bal * item.pakPerBal) + pak;
          return AlertDialog(
            title: Text(
              item.productName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tersedia: ${formatPakWithBal(item.totalAvailablePak, item.pakPerBal)}',
                    style: AppTypography.metadata(ctx),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: balCtrl,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDialogState(() => error = null),
                          decoration: InputDecoration(
                            labelText: 'Bal (${item.pakPerBal} Pak)',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: TextField(
                          controller: pakCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDialogState(() => error = null),
                          decoration: const InputDecoration(labelText: 'Pak'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Total: $totalPak Pak',
                    style: AppTypography.metadata(ctx).copyWith(
                      fontWeight: FontWeight.w700,
                      color: totalPak > item.totalAvailablePak
                          ? AppColors.danger
                          : AppColors.primary,
                      fontFeatures: AppTypography.tabular,
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      error!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () {
                  final b = int.tryParse(balCtrl.text.trim());
                  final p = int.tryParse(pakCtrl.text.trim());
                  if (b == null || p == null || b < 0 || p < 0) {
                    setDialogState(
                      () => error = 'Masukkan angka Bal dan Pak (>= 0).',
                    );
                    return;
                  }
                  final t = (b * item.pakPerBal) + p;
                  if (t > item.totalAvailablePak) {
                    setDialogState(
                      () => error =
                          'Melebihi sisa stok (${item.totalAvailablePak} Pak).',
                    );
                    return;
                  }
                  ref.read(posWizardProvider.notifier).setCartItemQty(
                        item,
                        qtyBal: b,
                        qtyPakRemainder: p,
                      );
                  Navigator.of(dialogCtx).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Terapkan'),
              ),
            ],
          );
        },
      ),
    );
    balCtrl.dispose();
    pakCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wiz = ref.watch(posWizardProvider);
    final store = wiz.store;
    if (store == null) {
      return const EmptyStateView(
        icon: Icons.storefront_outlined,
        title: 'Pilih Toko Terlebih Dahulu',
        description: 'Kembali ke Langkah 1 untuk memilih toko.',
      );
    }

    final catalogAsync = ref.watch(
      storeCatalogProvider((tripId: widget.tripId, storeId: store.storeId)),
    );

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
            children: [
              TextField(
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Cari nama atau kode produk...',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: double.infinity,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Semua Produk'),
                        selected: !_onlySpecialPrice,
                        onSelected: (_) =>
                            setState(() => _onlySpecialPrice = false),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Harga Khusus Toko'),
                        selected: _onlySpecialPrice,
                        onSelected: (_) =>
                            setState(() => _onlySpecialPrice = true),
                      ),
                    ],
                  ),
                ),
              ),
              if (wiz.errorMessage != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    wiz.errorMessage!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: catalogAsync.when(
            loading: () => const AppLoadingView(message: 'Memuat katalog trip...'),
            error: (err, _) => AppErrorView(
              message: 'Gagal memuat katalog: $err',
              onRetry: () => ref.invalidate(
                storeCatalogProvider(
                  (tripId: widget.tripId, storeId: store.storeId),
                ),
              ),
            ),
            data: (items) {
              final filtered = items.where((p) {
                if (_onlySpecialPrice && !p.hasSpecialPrice) return false;
                if (_query.isEmpty) return true;
                return p.productName.toLowerCase().contains(_query) ||
                    p.productCode.toLowerCase().contains(_query);
              }).toList();

              if (filtered.isEmpty) {
                final isBos =
                    ref.watch(appSessionProvider).value?.isBos ?? false;
                final hasFilter = _query.isNotEmpty || _onlySpecialPrice;
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          size: 48,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Produk Tidak Tersedia',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          hasFilter && items.isNotEmpty
                              ? 'Tidak ada barang yang cocok dengan pencarian atau filter.'
                              : 'Belum ada stok produk siap jual di armada konvoi saat ini.',
                          textAlign: TextAlign.center,
                          style: AppTypography.metadata(context),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            if (hasFilter && items.isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () => setState(() {
                                  _query = '';
                                  _onlySpecialPrice = false;
                                }),
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('Reset Filter'),
                              ),
                            if (isBos && items.isEmpty)
                              ElevatedButton.icon(
                                onPressed: () =>
                                    context.push(AppRoutes.ocrPurchase),
                                icon: const Icon(
                                  Icons.add_shopping_cart,
                                  size: 18,
                                ),
                                label: const Text('Muat / Beli Barang'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed: () => ref
                                  .read(posWizardProvider.notifier)
                                  .startBsReturnOnly(),
                              icon: const Icon(
                                Icons.assignment_return_outlined,
                                size: 18,
                              ),
                              label: const Text('Lanjut ke Retur BS Saja'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  ResponsiveGrid(
                    children: [
                      for (final item in filtered)
                        _CatalogOrderCard(
                          item: item,
                          cartLine: wiz.cartLines[item.productId],
                          unit: _unitByProduct[item.productId] ??
                              QuantityUnit.bal,
                          onUnitChanged: (u) => setState(
                            () => _unitByProduct[item.productId] = u,
                          ),
                          onQtyChanged: (bal, pak) {
                            ref.read(posWizardProvider.notifier).setCartItemQty(
                                  item,
                                  qtyBal: bal,
                                  qtyPakRemainder: pak,
                                );
                          },
                          onTapQuickInput: () => _openQuickQtyDialog(
                            context,
                            item,
                            wiz.cartLines[item.productId],
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${wiz.totalCartItems} barang (${wiz.totalCartPak} Pak)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.metadata(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatRupiah(wiz.grossTotal),
                      style: AppTypography.numberMedium(
                        context,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        label: '← Kembali',
                        variant: AppButtonVariant.secondary,
                        onPressed: () =>
                            ref.read(posWizardProvider.notifier).goToStep(1),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      flex: 3,
                      child: AppButton(
                        label: 'Lanjut ke Retur BS →',
                        onPressed: wiz.cartLines.isEmpty
                            ? null
                            : () => ref
                                .read(posWizardProvider.notifier)
                                .goToStep(3),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CatalogOrderCard extends StatelessWidget {
  const _CatalogOrderCard({
    required this.item,
    required this.cartLine,
    required this.unit,
    required this.onUnitChanged,
    required this.onQtyChanged,
    required this.onTapQuickInput,
  });

  final PosCatalogItem item;
  final PosCartLine? cartLine;
  final QuantityUnit unit;
  final ValueChanged<QuantityUnit> onUnitChanged;
  final void Function(int qtyBal, int qtyPakRemainder) onQtyChanged;
  final VoidCallback onTapQuickInput;

  @override
  Widget build(BuildContext context) {
    final qtyBal = cartLine?.qtyBal ?? 0;
    final qtyPak = cartLine?.qtyPakRemainder ?? 0;
    final activeValue = unit == QuantityUnit.bal ? qtyBal : qtyPak;

    final inCart = cartLine != null && cartLine!.qtyPakTotal > 0;
    return AppCard(
      borderColor: inCart ? AppColors.primary : AppColors.border,
      backgroundColor: inCart
          ? AppColors.primaryContainer.withValues(alpha: 0.25)
          : AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductThumbnail(
                imageLocalPath: item.imageLocalPath,
                imageUrl: item.imageUrl,
                size: 48,
                radius: 8,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusPill(
                          label: item.productCode,
                          tone: StatusTone.primary,
                          compact: true,
                        ),
                        if (inCart)
                          StatusPill(
                            label: 'Masuk: ${cartLine!.qtyPakTotal} Pak',
                            tone: StatusTone.primary,
                            compact: true,
                            icon: Icons.shopping_cart_checkout,
                          ),
                        if (item.hasSpecialPrice)
                          const StatusPill(
                            label: 'Harga Khusus',
                            tone: StatusTone.success,
                            compact: true,
                          ),
                        StatusPill(
                          label:
                              'Stok: ${formatPakWithBal(item.totalAvailablePak, item.pakPerBal)}',
                          tone: StatusTone.neutral,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      item.productName,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.vehicleBreakdownLabel,
                      style: AppTypography.metadata(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MoneyText(
                amount: item.effectiveSellPricePak,
                color: AppColors.primary,
              ),
              Text(
                ' / Pak (${formatRupiah(item.effectiveSellPriceBal)}/Bal)',
                style: AppTypography.metadata(context).copyWith(
                  fontFeatures: AppTypography.tabular,
                ),
              ),
            ],
          ),
          if (item.hasSpecialPrice)
            Text(
              'Harga standar: ${formatRupiah(item.standardSellPricePak)} / Pak',
              style: AppTypography.metadata(context).copyWith(
                decoration: TextDecoration.lineThrough,
              ),
            ),
          const Divider(height: 18),
          () {
            final summaryWidget = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cartLine == null
                      ? 'Belum dipesan'
                      : 'Pesan: ${formatOrderQtyLabel(qtyBal, qtyPak, cartLine!.qtyPakTotal)}',
                  style: AppTypography.metadata(context).copyWith(
                    fontWeight: FontWeight.w700,
                    color: cartLine == null
                        ? AppColors.textSecondary
                        : AppColors.primary,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
                if (cartLine != null)
                  MoneyText(
                    amount: cartLine!.subtotal,
                    color: AppColors.primary,
                  ),
              ],
            );
            final stepperWidget = QuantityStepper(
              value: activeValue,
              unit: unit,
              onUnitChanged: onUnitChanged,
              onValueTap: onTapQuickInput,
              onChanged: (nextVal) {
                if (unit == QuantityUnit.bal) {
                  onQtyChanged(nextVal, qtyPak);
                } else {
                  onQtyChanged(qtyBal, nextVal);
                }
              },
            );

            if (MediaQuery.sizeOf(context).width < 380) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summaryWidget,
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: stepperWidget,
                    ),
                  ),
                ],
              );
            }

            return Row(
              children: [
                Expanded(child: summaryWidget),
                const SizedBox(width: 8),
                Flexible(
                  fit: FlexFit.loose,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: stepperWidget,
                    ),
                  ),
                ),
              ],
            );
          }(),
        ],
      ),
    );
  }
}
