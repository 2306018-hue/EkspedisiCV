import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/router/app_router.dart';
import '../../catalog/presentation/store_offer_dialog.dart';
import '../../pos/presentation/pos_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../trips/domain/trip_entities.dart';
import '../../trips/presentation/trip_providers.dart';
import '../../trips/presentation/vehicle_priority_sheet.dart';
import '../domain/stock_entities.dart';
import 'stock_providers.dart';
import 'stock_transfer_sheet.dart';

class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  String _query = '';
  int? _selectedVehicleId;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider).value;
    final isBos = session?.isBos ?? false;
    final isPrimaryWriter = session?.isPrimaryWriter ?? true;
    final tripAsync = ref.watch(currentTripProvider);

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.surface,
            child: const ResponsiveContent(
              child: TabBar(
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                tabs: [
                  Tab(text: 'Stok Normal'),
                  Tab(text: 'Barang BS'),
                  Tab(text: 'Pindah Mobil'),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ResponsiveContent(
              child: tripAsync.when(
                loading: () => const AppLoadingView(),
                error: (err, _) => AppErrorView(
                  message: 'Gagal memuat data perjalanan: $err',
                  onRetry: () => ref.invalidate(currentTripProvider),
                ),
                data: (trip) {
                  if (trip == null) {
                    return TabBarView(
                      children: [
                        EmptyStateView(
                          icon: Icons.inventory_2_outlined,
                          title: 'Belum Ada Perjalanan Aktif',
                          description: isBos
                              ? 'Buat perjalanan baru di Beranda untuk memuat stok sisa kemarin dan pembelian gudang.'
                              : 'Menunggu Bos membuat dan memulai perjalanan aktif.',
                          actionLabel: isBos ? 'Buat Perjalanan' : null,
                          onAction: isBos
                              ? () => context.push(AppRoutes.createTrip)
                              : null,
                        ),
                        const EmptyStateView(
                          icon: Icons.assignment_return_outlined,
                          title: 'Belum Ada Barang BS',
                          description:
                              'Retur BS dari toko tercatat terpisah dan tidak pernah masuk ke stok normal.',
                        ),
                        const EmptyStateView(
                          icon: Icons.swap_horiz,
                          title: 'Belum Ada Pindah Antar-Mobil',
                          description:
                              'Pindah barang antar-mobil tersedia setelah perjalanan dibuat.',
                        ),
                      ],
                    );
                  }

                  return TabBarView(
                    children: [
                      _NormalStockTab(
                        trip: trip,
                        isBos: isBos,
                        isPrimaryWriter: isPrimaryWriter,
                        query: _query,
                        selectedVehicleId: _selectedVehicleId,
                        onQueryChanged: (q) => setState(() => _query = q),
                        onVehicleSelected: (vid) =>
                            setState(() => _selectedVehicleId = vid),
                      ),
                      const _TripBsTab(),
                      _TransferHistoryTab(
                        trip: trip,
                        isBos: isBos,
                        isPrimaryWriter: isPrimaryWriter,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NormalStockTab extends ConsumerWidget {
  const _NormalStockTab({
    required this.trip,
    required this.isBos,
    required this.isPrimaryWriter,
    required this.query,
    required this.selectedVehicleId,
    required this.onQueryChanged,
    required this.onVehicleSelected,
  });

  final TripEntity trip;
  final bool isBos;
  final bool isPrimaryWriter;
  final String query;
  final int? selectedVehicleId;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<int?> onVehicleSelected;

  void _showStoreOfferPreviewDialog(
    BuildContext context,
    ProductFleetStock item,
  ) {
    StoreOfferDialog.show(
      context,
      code: item.productCode,
      name: item.productName,
      warehouseName: item.warehouseName,
      description: item.description,
      pakPerBal: item.pakPerBal,
      pakPerDus: item.pakPerDus,
      sellPricePak: item.defaultSellPricePak,
      imageLocalPath: item.imageLocalPath,
      imageUrl: item.imageUrl,
      carriedQtyPak: item.totalQtyPak,
    );
  }

  void _showProductStockDetail(BuildContext context, ProductFleetStock item) {
    final cleanDesc = item.description?.trim();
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
              SheetHeader(
                title: item.productName,
                subtitle:
                    '${item.productCode} • ${item.warehouseName ?? 'Gudang Asal'}',
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProductThumbnail(
                    imageLocalPath: item.imageLocalPath,
                    imageUrl: item.imageUrl,
                    size: 88,
                    radius: 12,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${formatRupiah(item.defaultSellPricePak)} / Pak',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                            fontFeatures: AppTypography.tabular,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '1 Bal (${item.pakPerBal} Pak) = ${formatRupiah(item.sellPriceBal)}'
                          '${item.pakPerDus != null ? ' • 1 Dus = ${item.pakPerDus} Pak' : ''}',
                          style: AppTypography.metadata(ctx).copyWith(
                            fontFeatures: AppTypography.tabular,
                          ),
                        ),
                        const SizedBox(height: 6),
                        StatusPill(
                          label:
                              'Total Armada: ${formatPakWithBal(item.totalQtyPak, item.pakPerBal)}',
                          tone: item.totalQtyPak > 0
                              ? StatusTone.success
                              : StatusTone.neutral,
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                ],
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
                      'Deskripsi Produk',
                      style: AppTypography.metadata(ctx).copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (cleanDesc != null && cleanDesc.isNotEmpty)
                          ? cleanDesc
                          : 'Belum ada deskripsi produk.',
                      style: TextStyle(
                        fontSize: 13,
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
              const SizedBox(height: AppSpacing.sm),
              for (final vs in item.vehicleStocks) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.controlRadius,
                    ),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'P${vs.deductionPriority} • ${vs.vehicleName}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (isBos && vs.movingAvgCostPak != null)
                              Text(
                                'HPP Rata-Rata: ${formatRupiah(vs.movingAvgCostPak!)} / Pak',
                                style: AppTypography.metadata(
                                  ctx,
                                  color: AppColors.primary,
                                ).copyWith(
                                  fontFeatures: AppTypography.tabular,
                                ),
                              ),
                          ],
                        ),
                      ),
                      StatusPill(
                        label: formatPakWithBal(vs.qtyPak, item.pakPerBal),
                        tone: vs.qtyPak > 0
                            ? StatusTone.success
                            : StatusTone.neutral,
                        compact: true,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Mode Penawaran',
                      icon: Icons.storefront_outlined,
                      variant: AppButtonVariant.secondary,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _showStoreOfferPreviewDialog(context, item);
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Tutup',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stockAsync = ref.watch(fleetStockProvider);
    final validVehicleId =
        trip.vehicles.any((v) => v.vehicleId == selectedVehicleId)
            ? selectedVehicleId
            : null;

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
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => onQueryChanged(v.trim().toLowerCase()),
                      decoration: const InputDecoration(
                        hintText: 'Cari nama atau kode barang...',
                        prefixIcon: Icon(Icons.search, size: 20),
                      ),
                    ),
                  ),
                  if (isBos && isPrimaryWriter) ...[
                    const SizedBox(width: AppSpacing.xs),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            context.push(AppRoutes.warehousePurchase),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Beli'),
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
                    const SizedBox(width: AppSpacing.xs),
                    SizedBox(
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            VehiclePrioritySheet.show(context, trip),
                        icon: const Icon(Icons.low_priority, size: 18),
                        label: const Text('Prioritas'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.border),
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
              SizedBox(
                width: double.infinity,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _VehicleChip(
                        label: 'Semua Mobil',
                        selected: validVehicleId == null,
                        onTap: () => onVehicleSelected(null),
                      ),
                      for (final v in trip.vehicles) ...[
                        const SizedBox(width: 8),
                        _VehicleChip(
                          label: 'P${v.deductionPriority} • ${v.vehicleCode}',
                          selected: validVehicleId == v.vehicleId,
                          onTap: () => onVehicleSelected(v.vehicleId),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: stockAsync.when(
            loading: () => const AppLoadingView(),
            error: (err, _) => AppErrorView(
              message: 'Gagal memuat saldo stok: $err',
              onRetry: () => ref.invalidate(fleetStockProvider),
            ),
            data: (items) {
              final filtered = items.where((item) {
                if (validVehicleId != null &&
                    item.qtyForVehicle(validVehicleId) <= 0) {
                  return false;
                }
                if (query.isEmpty) return true;
                return item.productName.toLowerCase().contains(query) ||
                    item.productCode.toLowerCase().contains(query);
              }).toList();

              if (filtered.isEmpty) {
                final hasFilter = query.isNotEmpty || validVehicleId != null;
                if (hasFilter && items.isNotEmpty) {
                  return EmptyStateView(
                    icon: Icons.search_off_outlined,
                    title: 'Produk Tidak Ditemukan',
                    description:
                        'Tidak ada barang yang cocok dengan pencarian atau filter mobil yang dipilih.',
                    actionLabel: 'Tampilkan Semua Mobil',
                    onAction: () {
                      onQueryChanged('');
                      onVehicleSelected(null);
                    },
                  );
                }
                return EmptyStateView(
                  icon: Icons.inventory_2_outlined,
                  title: 'Belum Ada Stok di Armada',
                  description: isBos
                      ? 'Catat pembelian gudang manual untuk mengisi muatan mobil pada perjalanan ini.'
                      : 'Belum ada muatan barang pada mobil yang dipilih.',
                  actionLabel:
                      (isBos && isPrimaryWriter) ? 'Beli Gudang Manual' : null,
                  onAction: (isBos && isPrimaryWriter)
                      ? () => context.push(AppRoutes.warehousePurchase)
                      : null,
                );
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  84,
                ),
                children: [
                  ResponsiveGrid(
                    children: [
                      for (final item in filtered)
                        AppCard(
                          onTap: () => _showProductStockDetail(context, item),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        StatusPill(
                                          label: item.productCode,
                                          tone: StatusTone.primary,
                                          compact: true,
                                        ),
                                        StatusPill(
                                          label: formatPakWithBal(
                                            validVehicleId != null
                                                ? item.qtyForVehicle(
                                                    validVehicleId,
                                                  )
                                                : item.totalQtyPak,
                                            item.pakPerBal,
                                          ),
                                          tone: StatusTone.success,
                                          compact: true,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.canvas,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.info_outline,
                                          size: 13,
                                          color: AppColors.primary,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Detail',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                item.productName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Jual: ${formatRupiah(item.defaultSellPricePak)}/Pak • ${formatRupiah(item.sellPriceBal)}/Bal',
                                style: AppTypography.metadata(
                                  context,
                                ).copyWith(
                                  fontFeatures: AppTypography.tabular,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final vs in item.vehicleStocks)
                                    if (vs.qtyPak > 0)
                                      StatusPill(
                                        label:
                                            '${vs.vehicleCode}: ${formatPakWithBal(vs.qtyPak, item.pakPerBal)}',
                                        tone: StatusTone.neutral,
                                        compact: true,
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

class _TransferHistoryTab extends ConsumerWidget {
  const _TransferHistoryTab({
    required this.trip,
    required this.isBos,
    required this.isPrimaryWriter,
  });

  final TripEntity trip;
  final bool isBos;
  final bool isPrimaryWriter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transfersAsync = ref.watch(tripTransfersProvider);
    final canTransfer = isPrimaryWriter && (trip.isActive || (isBos && trip.isPrep));
    final isTablet = isTabletLayout(context);
    final actionLabel = canTransfer
        ? 'Pindah Barang Antar-Mobil'
        : !isPrimaryWriter
            ? 'Mode Lihat (Terkunci)'
            : 'Tersedia Saat Perjalanan Aktif';

    return Column(
      children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: isTablet
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Perpindahan Barang Antar-Mobil',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Saldo tetap seimbang dan membawa HPP asalnya.',
                            style: AppTypography.metadata(context),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    ElevatedButton.icon(
                      onPressed: canTransfer
                          ? () => StockTransferSheet.show(context, trip)
                          : null,
                      icon: Icon(
                        canTransfer ? Icons.swap_horiz : Icons.lock_outline,
                        size: 18,
                      ),
                      label: Text(
                        actionLabel,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 48),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.controlRadius,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : AppButton(
                  label: actionLabel,
                  icon: canTransfer ? Icons.swap_horiz : Icons.lock_outline,
                  onPressed: canTransfer
                      ? () => StockTransferSheet.show(context, trip)
                      : null,
                ),
        ),
        const Divider(height: 1),
        Expanded(
          child: transfersAsync.when(
            loading: () => const AppLoadingView(),
            error: (err, _) => AppErrorView(
              message: 'Gagal memuat riwayat pindah stok: $err',
              onRetry: () => ref.invalidate(tripTransfersProvider),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.swap_horiz,
                  title: 'Belum Ada Pindah Antar-Mobil',
                  description:
                      'Pemindahan barang antar-mobil selalu menjaga saldo seimbang dan membawa HPP asalnya.',
                );
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  84,
                ),
                children: [
                  ResponsiveGrid(
                    children: [
                      for (final tr in items)
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  StatusPill(
                                    label: tr.productCode,
                                    tone: StatusTone.primary,
                                    compact: true,
                                  ),
                                  StatusPill(
                                    label: formatPakWithBal(
                                      tr.qtyPak,
                                      tr.pakPerBal,
                                    ),
                                    tone: StatusTone.success,
                                    compact: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                tr.productName,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${tr.fromVehicleName} → ${tr.toVehicleName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                              if (isBos && tr.unitCostPak != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'HPP Asal Dibawa: ${formatRupiah(tr.unitCostPak!)} / Pak',
                                  style: AppTypography.metadata(context),
                                ),
                              ],
                              if (tr.notes != null && tr.notes!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Catatan: ${tr.notes}',
                                  style: AppTypography.metadata(context),
                                ),
                              ],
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

class _TripBsTab extends ConsumerWidget {
  const _TripBsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bsAsync = ref.watch(tripBsGroupedProvider);

    return bsAsync.when(
      loading: () => const AppLoadingView(),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat daftar barang BS: $err',
        onRetry: () => ref.invalidate(tripBsGroupedProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyStateView(
            icon: Icons.assignment_return_outlined,
            title: 'Belum Ada Barang BS',
            description:
                'Barang BS dari retur toko pada perjalanan ini akan dikelompokkan per Gudang Tujuan & Kategori BS.',
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            84,
          ),
          children: [
            ResponsiveGrid(
              children: [
                for (final item in items)
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: StatusPill(
                                label: item.warehouseName,
                                tone: StatusTone.primary,
                                compact: true,
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusPill(
                              label: '${item.totalQtyPak} satuan',
                              tone: StatusTone.danger,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          item.categoryName,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${item.returnCount} kali retur toko',
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.metadata(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            MoneyText(
                              amount: item.totalValue,
                              color: AppColors.danger,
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
    );
  }
}

class _VehicleChip extends StatelessWidget {
  const _VehicleChip({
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
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primaryContainer,
      backgroundColor: AppColors.canvas,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
      ),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? AppColors.primary : AppColors.textSecondary,
      ),
    );
  }
}
