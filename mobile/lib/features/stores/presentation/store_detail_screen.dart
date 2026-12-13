import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/router/app_router.dart';
import '../../master_data/domain/master_entities.dart';
import '../../master_data/presentation/master_providers.dart';
import '../../pos/data/local_pos_repository.dart';
import '../../pos/presentation/pos_receivable_sheet.dart';
import '../../shell/app_session_provider.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_store_repository.dart';
import '../domain/store_entities.dart';
import 'store_form_sheet.dart';
import 'store_providers.dart';
import 'store_qr_sheet.dart';

class StoreDetailScreen extends ConsumerWidget {
  const StoreDetailScreen({super.key, required this.storeId});

  final int storeId;

  void _onServeStorePressed(BuildContext context, AppShellState? shellState) {
    final isPrimary = shellState?.isPrimaryWriter ?? true;
    final hasActiveTrip = shellState?.hasActiveTrip ?? false;

    if (!isPrimary) {
      _showNotice(
        context,
        title: 'Perangkat dalam Mode Lihat',
        message:
            'Layanan toko hanya dapat dicatat melalui HP Utama Pencatat.',
      );
      return;
    }

    if (!hasActiveTrip) {
      _showNotice(
        context,
        title: 'Perjalanan Belum Aktif',
        message:
            'Buka perjalanan aktif terlebih dahulu sebelum melayani transaksi atau retur BS toko.',
      );
      return;
    }

    context.push('${AppRoutes.posVisit}?storeId=$storeId');
  }

  void _showNotice(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(message, style: AppTypography.metadata(ctx)),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Mengerti',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeAsync = ref.watch(storeDetailProvider(storeId));
    final shellState = ref.watch(appSessionProvider).value;
    final isBos = shellState?.isBos ?? false;
    final isPrimaryWriter = shellState?.isPrimaryWriter ?? true;

    return storeAsync.when(
      loading: () => const Scaffold(
        body: AppLoadingView(message: 'Memuat detail toko...'),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Detail Toko')),
        body: AppErrorView(
          message: 'Gagal memuat detail toko: $err',
          onRetry: () => ref.invalidate(storeDetailProvider(storeId)),
        ),
      ),
      data: (store) {
        if (store == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detail Toko')),
            body: const EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'Toko Tidak Ditemukan',
              description: 'Data toko tidak tersedia di basis data lokal.',
            ),
          );
        }

        return DefaultTabController(
          length: 4,
          child: Scaffold(
            backgroundColor: AppColors.canvas,
            appBar: AppBar(
              title: Text(
                store.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              actions: [
                if (isPrimaryWriter)
                  IconButton(
                    tooltip: 'Ubah Data Toko',
                    onPressed: () => StoreFormSheet.show(context, store),
                    icon: const Icon(Icons.edit_outlined),
                  ),
              ],
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(height: 1),
              ),
            ),
            body: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: ResponsiveContent(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    StatusPill(
                                      label: store.code,
                                      tone: StatusTone.primary,
                                      compact: true,
                                    ),
                                    const SizedBox(width: 8),
                                    StatusPill(
                                      label:
                                          store.isActive ? 'Aktif' : 'Nonaktif',
                                      tone: store.isActive
                                          ? StatusTone.success
                                          : StatusTone.neutral,
                                      compact: true,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  store.name,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                if (store.ownerName != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Pemilik: ${store.ownerName}',
                                    style: AppTypography.metadata(context),
                                  ),
                                ],
                                if (store.phone != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'HP: ${store.phone}',
                                    style: AppTypography.metadata(context),
                                  ),
                                ],
                                if (store.address != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    store.address!,
                                    style: AppTypography.metadata(context),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.md),
                                Row(
                                  children: [
                                    Expanded(
                                      child: AppButton(
                                        label: 'Kartu QR',
                                        icon: Icons.qr_code_2,
                                        variant: AppButtonVariant.secondary,
                                        onPressed: () =>
                                            StoreQrSheet.show(context, store),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: AppButton(
                                        label: 'Layani Toko',
                                        icon: Icons.point_of_sale,
                                        onPressed: () => _onServeStorePressed(
                                          context,
                                          shellState,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: AppCard(
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Total Hutang',
                                        style: AppTypography.metadata(context),
                                      ),
                                      const SizedBox(height: 4),
                                      MoneyText(
                                        amount: store.outstandingDebt,
                                        color: store.hasDebt
                                            ? AppColors.danger
                                            : AppColors.textPrimary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (store.hasDeposit) ...[
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: AppCard(
                                    padding: const EdgeInsets.all(AppSpacing.sm),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Deposit Toko',
                                          style:
                                              AppTypography.metadata(context),
                                        ),
                                        const SizedBox(height: 4),
                                        MoneyText(
                                          amount: store.depositBalance,
                                          color: AppColors.success,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _TabHeaderDelegate(
                    Container(
                      color: AppColors.surface,
                      child: Column(
                        children: [
                          const Divider(height: 1),
                          TabBar(
                            labelColor: AppColors.primary,
                            unselectedLabelColor: AppColors.textSecondary,
                            indicatorColor: AppColors.primary,
                            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                            labelStyle: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            unselectedLabelStyle: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                            ),
                            tabs: [
                              const Tab(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Transaksi'),
                                ),
                              ),
                              const Tab(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Hutang'),
                                ),
                              ),
                              Tab(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    store.hasDeposit
                                        ? 'BS & Deposit'
                                        : 'Retur BS',
                                  ),
                                ),
                              ),
                              const Tab(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Harga Khusus'),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 1),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              body: ResponsiveContent(
                child: TabBarView(
                  children: [
                    _StoreInvoicesTab(storeId: storeId),
                    _StoreReceivablesTab(storeId: storeId),
                    _StoreDepositTab(store: store),
                    _StoreSpecialPricesTab(
                      storeId: storeId,
                      isBos: isBos,
                      isPrimaryWriter: isPrimaryWriter,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TabHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _TabHeaderDelegate(this.child);

  final Widget child;

  @override
  double get minExtent => 50;

  @override
  double get maxExtent => 50;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => child;

  @override
  bool shouldRebuild(covariant _TabHeaderDelegate oldDelegate) => false;
}

class _StoreInvoicesTab extends ConsumerWidget {
  const _StoreInvoicesTab({required this.storeId});

  final int storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(storeHistoryProvider(storeId));

    return historyAsync.when(
      loading: () => const AppLoadingView(),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat riwayat transaksi: $err',
        onRetry: () => ref.invalidate(storeHistoryProvider(storeId)),
      ),
      data: (history) {
        if (history.invoices.isEmpty) {
          return const EmptyStateView(
            icon: Icons.receipt_long_outlined,
            title: 'Belum Ada Transaksi Toko',
            description: 'Riwayat nota penjualan untuk toko ini akan muncul di sini.',
          );
        }

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            for (final inv in history.invoices) ...[
              AppCard(
                onTap: () => context.push('/pos/receipt/${inv.id}'),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inv.invoiceNo,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          inv.paymentStatus == 'paid'
                              ? 'Lunas'
                              : 'Sisa: ${formatRupiah(inv.remainingDebt)}',
                          style: AppTypography.metadata(context),
                        ),
                      ],
                    ),
                    MoneyText(amount: inv.netPayable),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ],
        );
      },
    );
  }
}

class _StoreReceivablesTab extends ConsumerWidget {
  const _StoreReceivablesTab({required this.storeId});

  final int storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(storeHistoryProvider(storeId));
    final shellState = ref.watch(appSessionProvider).value;
    final trip = ref.watch(currentTripProvider).value;
    final isPrimary = shellState?.isPrimaryWriter ?? false;
    final isBos = shellState?.isBos ?? false;
    final canPay = isPrimary && ((trip != null && trip.isActive) || isBos);

    return historyAsync.when(
      loading: () => const AppLoadingView(),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat tagihan toko: $err',
        onRetry: () => ref.invalidate(storeHistoryProvider(storeId)),
      ),
      data: (history) {
        if (history.receivables.isEmpty) {
          return const EmptyStateView(
            icon: Icons.check_circle_outline,
            title: 'Tidak Ada Tunggakan',
            description: 'Semua tagihan toko ini sudah lunas atau belum ada kredit.',
          );
        }

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            for (final rec in history.receivables) ...[
              AppCard(
                onTap: () => context.push('/pos/receipt/${rec.id}'),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rec.invoiceNo,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Jatuh tempo: ${rec.dueDate ?? "-"}',
                            style: AppTypography.metadata(context),
                          ),
                          const SizedBox(height: 4),
                          MoneyText(
                            amount: rec.remainingDebt,
                            color: AppColors.danger,
                          ),
                        ],
                      ),
                    ),
                    if (canPay)
                      ElevatedButton(
                        onPressed: () async {
                          final cond = await ref
                              .read(posRepositoryProvider)
                              .getStoreConditionById(storeId);
                          if (cond == null || !context.mounted) return;
                          final ok = await PosReceivableSheet.show(
                            context,
                            tripId: (trip != null && trip.isActive) ? trip.id : 0,
                            store: cond,
                            entryMethod: 'manual_code',
                            manualCodeReason: 'Dari Detail Toko',
                            startedAt: DateTime.now().toIso8601String(),
                            initialInvoiceId: rec.id,
                          );
                          if (ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Pembayaran piutang berhasil dicatat.',
                                ),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                        ),
                        child: const Text('Bayar'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ],
        );
      },
    );
  }
}

class _StoreDepositTab extends ConsumerWidget {
  const _StoreDepositTab({required this.store});

  final StoreEntity store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(storeHistoryProvider(store.id!));

    return historyAsync.when(
      loading: () => const AppLoadingView(),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat riwayat deposit: $err',
        onRetry: () => ref.invalidate(storeHistoryProvider(store.id!)),
      ),
      data: (history) {
        if (history.depositEvents.isEmpty && history.bsReturns.isEmpty) {
          return EmptyStateView(
            icon: Icons.assignment_return_outlined,
            title: store.hasDeposit
                ? 'Saldo Deposit: ${formatRupiah(store.depositBalance)}'
                : 'Belum Ada Retur BS',
            description: store.hasDeposit
                ? 'Kelebihan potongan retur BS toko otomatis disimpan menjadi Deposit Toko di sini.'
                : 'Riwayat retur barang rusak (BS) toko akan tampil di sini.',
          );
        }

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            for (final bs in history.bsReturns) ...[
              AppCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Retur BS Toko',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            bs.excessToDeposit > 0
                                ? 'Potong Nota: ${formatRupiah(bs.deductedToInvoice)} • Kelebihan: ${formatRupiah(bs.excessToDeposit)}'
                                : 'Potong Nota: ${formatRupiah(bs.deductedToInvoice)}',
                            style: AppTypography.metadata(context),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    MoneyText(
                      amount: bs.totalBsValue,
                      color: AppColors.danger,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            for (final ev in history.depositEvents) ...[
              AppCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ev.direction == 'credit'
                                ? 'Kelebihan Retur / Deposit'
                                : 'Pemakaian Saldo di Nota',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            ev.referenceType,
                            style: AppTypography.metadata(context),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    MoneyText(
                      amount: ev.amount,
                      color: ev.direction == 'credit'
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ],
        );
      },
    );
  }
}

class _StoreSpecialPricesTab extends ConsumerWidget {
  const _StoreSpecialPricesTab({
    required this.storeId,
    required this.isBos,
    required this.isPrimaryWriter,
  });

  final int storeId;
  final bool isBos;
  final bool isPrimaryWriter;

  Future<void> _openSpecialPriceForm(
    BuildContext context, {
    StoreSpecialPriceEntity? existing,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _SpecialPriceFormSheet(
        storeId: storeId,
        existing: existing,
      ),
    );
  }

  Future<void> _deleteSpecialPrice(
    BuildContext context,
    WidgetRef ref,
    StoreSpecialPriceEntity item,
  ) async {
    final confirmed = await ConfirmBottomSheet.show(
      context,
      title: 'Hapus Harga Khusus?',
      description:
          'Harga untuk ${item.productName} di toko ini akan kembali ke harga standar (${formatRupiah(item.defaultSellPricePak)} / Pak).',
      confirmLabel: 'Hapus',
      isDangerous: true,
    );
    if (!confirmed) return;

    await ref.read(storeRepositoryProvider).deleteStoreSpecialPrice(item.id);
    ref.invalidate(storeSpecialPricesProvider(storeId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pricesAsync = ref.watch(storeSpecialPricesProvider(storeId));
    final canEdit = isBos && isPrimaryWriter;

    return Column(
      children: [
        if (!isBos)
          Container(
            width: double.infinity,
            color: AppColors.primaryContainer,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 8,
            ),
            child: const Text(
              'Mode Kru: hanya dapat melihat harga khusus toko. Perubahan harga hanya oleh Bos.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
        Expanded(
          child: pricesAsync.when(
            loading: () => const AppLoadingView(),
            error: (err, _) => AppErrorView(
              message: 'Gagal memuat harga khusus: $err',
              onRetry: () => ref.invalidate(storeSpecialPricesProvider(storeId)),
            ),
            data: (items) {
              if (items.isEmpty) {
                return EmptyStateView(
                  icon: Icons.sell_outlined,
                  title: 'Belum Ada Harga Khusus',
                  description:
                      'Toko ini memakai harga jual standar untuk semua produk.',
                  actionLabel: canEdit ? 'Atur Harga Khusus' : null,
                  onAction: canEdit ? () => _openSpecialPriceForm(context) : null,
                );
              }

              return ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  if (canEdit) ...[
                    AppButton(
                      label: 'Atur Harga Khusus Produk',
                      icon: Icons.add,
                      onPressed: () => _openSpecialPriceForm(context),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  ResponsiveGrid(
                    children: [
                      for (final item in items)
                        AppCard(
                          onTap: canEdit
                              ? () => _openSpecialPriceForm(
                                    context,
                                    existing: item,
                                  )
                              : null,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  StatusPill(
                                    label: item.productCode,
                                    tone: StatusTone.primary,
                                    compact: true,
                                  ),
                                  const Spacer(),
                                  if (canEdit)
                                    IconButton(
                                      tooltip: 'Hapus Harga Khusus',
                                      onPressed: () => _deleteSpecialPrice(
                                        context,
                                        ref,
                                        item,
                                      ),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: AppColors.danger,
                                        size: 20,
                                      ),
                                    ),
                                ],
                              ),
                              Text(
                                item.productName,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Harga Khusus / Pak',
                                        style: AppTypography.metadata(context),
                                      ),
                                      MoneyText(
                                        amount: item.specialSellPricePak,
                                        color: AppColors.primary,
                                      ),
                                      Text(
                                        '1 Bal = ${formatRupiah(item.specialSellPriceBal)}',
                                        style: AppTypography.metadata(context)
                                            .copyWith(
                                              fontFeatures:
                                                  AppTypography.tabular,
                                            ),
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Harga Standar',
                                        style: AppTypography.metadata(context),
                                      ),
                                      MoneyText(
                                        amount: item.defaultSellPricePak,
                                        color: AppColors.textSecondary,
                                      ),
                                      if (item.diffPerPak != 0)
                                        Text(
                                          item.diffPerPak > 0
                                              ? 'Hemat ${formatRupiah(item.diffPerPak)}/Pak'
                                              : '+${formatRupiah(-item.diffPerPak)}/Pak',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: item.diffPerPak > 0
                                                ? AppColors.success
                                                : AppColors.warning,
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
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SpecialPriceFormSheet extends ConsumerStatefulWidget {
  const _SpecialPriceFormSheet({required this.storeId, this.existing});

  final int storeId;
  final StoreSpecialPriceEntity? existing;

  @override
  ConsumerState<_SpecialPriceFormSheet> createState() =>
      _SpecialPriceFormSheetState();
}

class _SpecialPriceFormSheetState
    extends ConsumerState<_SpecialPriceFormSheet> {
  int? _productId;
  late final TextEditingController _priceCtrl;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _productId = widget.existing?.productId;
    _priceCtrl = TextEditingController(
      text: widget.existing != null
          ? '${widget.existing!.specialSellPricePak}'
          : '',
    );
    _priceCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;

    try {
      await ref.read(storeRepositoryProvider).saveStoreSpecialPrice(
            storeId: widget.storeId,
            productId: _productId ?? 0,
            sellPricePak: price,
          );
      ref.invalidate(storeSpecialPricesProvider(widget.storeId));
      if (mounted) Navigator.of(context).pop();
    } on StoreValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan harga khusus: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = (ref.watch(productsProvider).value ?? const <ProductEntity>[])
        .where((p) => p.isActive || p.id == _productId)
        .toList();
    final selectedProduct = products.cast<ProductEntity?>().firstWhere(
          (p) => p?.id == _productId,
          orElse: () => null,
        );
    final typedPrice = int.tryParse(_priceCtrl.text.trim());
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        bottomInset + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null
                  ? 'Tambah Harga Khusus Toko'
                  : 'Ubah Harga Khusus Toko',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<int>(
              initialValue: selectedProduct?.id,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Pilih Produk'),
              items: [
                for (final p in products)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(
                      '${p.name} (Std: ${formatRupiah(p.defaultSellPricePak)})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: widget.existing == null
                  ? (v) => setState(() => _productId = v)
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Harga Khusus / Pak (Rp)',
                hintText: 'Contoh: 4200',
              ),
            ),
            if (selectedProduct != null &&
                typedPrice != null &&
                typedPrice > 0) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '1 Bal (${selectedProduct.pakPerBal} Pak) = ${formatRupiah(typedPrice * selectedProduct.pakPerBal)}',
                style: AppTypography.metadata(context).copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTypography.tabular,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Simpan Harga Khusus',
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
