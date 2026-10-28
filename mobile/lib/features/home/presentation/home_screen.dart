import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/router/app_router.dart';
import '../../pos/domain/pos_entities.dart';
import '../../pos/presentation/pos_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/presentation/stock_transfer_sheet.dart';
import '../../stock/presentation/transit_damage_sheet.dart';
import '../../trips/domain/trip_entities.dart';
import '../../trips/presentation/trip_providers.dart';
import '../../trips/presentation/vehicle_priority_sheet.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _confirmStartTrip(
    BuildContext context,
    WidgetRef ref,
    TripEntity trip,
  ) async {
    final confirmed = await ConfirmBottomSheet.show(
      context,
      title: 'Mulai Perjalanan Sekarang?',
      description:
          'Status perjalanan berubah menjadi Aktif dan terkunci pada HP Utama ini agar pencatatan Kru di jalan aman.',
      confirmLabel: 'Mulai Perjalanan',
      summaryLines: [
        SummaryLine(label: 'Kode Trip', value: trip.tripCode),
        SummaryLine(label: 'Armada', value: '${trip.vehicleCount} Mobil'),
        SummaryLine(
          label: 'Total Muatan Siap Jual',
          value: '${trip.normalStockPakTotal} Pak',
          isHighlighted: true,
        ),
        SummaryLine(
          label: 'Uang Jalan',
          value: formatRupiah(trip.openingCash),
        ),
      ],
    );
    if (!confirmed) return;

    await ref.read(currentTripProvider.notifier).activateTrip(trip.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Perjalanan aktif dimulai!')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(appSessionProvider);
    final tripAsync = ref.watch(currentTripProvider);
    final metrics = ref.watch(tripPosMetricsProvider).value;

    return sessionAsync.when(
      loading: () => const AppLoadingView(),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat beranda: $err',
        onRetry: () => ref.read(appSessionProvider.notifier).refresh(),
      ),
      data: (shellState) => tripAsync.when(
        loading: () => const AppLoadingView(),
        error: (err, _) => AppErrorView(
          message: 'Gagal memuat status perjalanan: $err',
          onRetry: () => ref.invalidate(currentTripProvider),
        ),
        data: (trip) {
          final isBos = shellState.isBos;
          final isPrimary = shellState.isPrimaryWriter;

          return ResponsiveContent(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                84,
              ),
              children: [
                ResponsiveGrid(
                  children: [
                    _buildTripHeroCard(
                      context,
                      ref,
                      trip: trip,
                      isBos: isBos,
                      isPrimary: isPrimary,
                    ),
                    _buildSummaryCard(
                      context,
                      trip: trip,
                      metrics: metrics,
                      isBos: isBos,
                      pendingSync: shellState.health.pendingSyncCount,
                    ),
                  ],
                ),
                if (trip != null && trip.isPrep && isBos) ...[
                  const SizedBox(height: AppSpacing.md),
                  _buildPrepChecklistCard(
                    context,
                    trip: trip,
                    isPrimary: isPrimary,
                  ),
                ],
                if (trip != null && trip.isActive) ...[
                  const SizedBox(height: AppSpacing.md),
                  _buildActiveShortcutsCard(
                    context,
                    trip: trip,
                    isBos: isBos,
                    isPrimary: isPrimary,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTripHeroCard(
    BuildContext context,
    WidgetRef ref, {
    required TripEntity? trip,
    required bool isBos,
    required bool isPrimary,
  }) {
    if (trip == null) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StatusPill(
              label: 'Siap Memulai Perjalanan',
              tone: StatusTone.neutral,
              icon: Icons.directions_car_outlined,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Belum Ada Perjalanan Aktif',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              isBos
                  ? 'Pilih armada konvoi, atur urutan potong stok mobil, dan tarik stok sisa kemarin otomatis.'
                  : 'Menunggu Bos membuat dan memulai perjalanan aktif. Setelah dimulai, gunakan tombol Scan di tengah bawah untuk melayani toko.',
              style: AppTypography.metadata(context),
            ),
            if (isBos) ...[
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: isPrimary
                    ? 'Buat Perjalanan Baru'
                    : 'Mode Lihat (Terkunci)',
                icon: isPrimary ? Icons.add_road : Icons.lock_outline,
                onPressed: isPrimary
                    ? () => context.push(AppRoutes.createTrip)
                    : null,
              ),
            ],
          ],
        ),
      );
    }

    if (trip.isPrep) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusPill(
              label: 'Fase Persiapan • ${trip.vehicleCount} Mobil',
              tone: StatusTone.warning,
              icon: Icons.inventory_outlined,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              trip.tripCode,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              isBos
                  ? 'Selesaikan pembelian gudang dan cek prioritas mobil sebelum konvoi berangkat.'
                  : 'Bos sedang menyiapkan muatan gudang dan prioritas mobil.',
              style: AppTypography.metadata(context),
            ),
            if (isBos) ...[
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: isPrimary
                    ? 'Mulai Perjalanan'
                    : 'Mode Lihat (Terkunci)',
                icon: isPrimary ? Icons.play_arrow_rounded : Icons.lock_outline,
                onPressed:
                    isPrimary ? () => _confirmStartTrip(context, ref, trip) : null,
              ),
            ],
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusPill(
            label: 'Trip Aktif • ${trip.vehicleCount} Mobil',
            tone: StatusTone.success,
            icon: Icons.local_shipping_outlined,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            trip.tripCode,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Prioritas Potong: ${trip.vehicles.map((v) => v.vehicleCode).join(" → ")}',
            style: AppTypography.metadata(context).copyWith(
              fontFeatures: AppTypography.tabular,
            ),
          ),
          if (isBos) ...[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Rekonsiliasi & Tutup Trip',
              icon: Icons.fact_check_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: () => context.push(AppRoutes.tripClosing),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPrepChecklistCard(
    BuildContext context, {
    required TripEntity trip,
    required bool isPrimary,
  }) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Checklist Persiapan Gudang',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _ChecklistTile(
            stepNumber: '1',
            title: 'Stok Sisa Kemarin',
            subtitle: trip.carryOverPakTotal > 0
                ? '${trip.carryOverPakTotal} Pak otomatis ditarik dari trip sebelumnya'
                : 'Tidak ada sisa stok dari trip sebelumnya',
            isDone: true,
            onTap: () => context.go(AppRoutes.stock),
          ),
          const Divider(height: 20),
          _ChecklistTile(
            stepNumber: '2',
            title: 'Pembelian Gudang & Penebusan BS',
            subtitle: trip.purchaseCount > 0
                ? '${trip.purchaseCount} nota tersimpan (${formatRupiah(trip.purchaseCostTotal ?? 0)})'
                : 'Belum ada pembelian gudang — ketuk untuk input manual',
            isDone: trip.purchaseCount > 0,
            onTap: isPrimary
                ? () => context.push(AppRoutes.warehousePurchase)
                : null,
          ),
          const Divider(height: 20),
          _ChecklistTile(
            stepNumber: '3',
            title: 'Cek Muatan & Prioritas Mobil',
            subtitle:
                'Urutan: ${trip.vehicles.map((v) => "P${v.deductionPriority} ${v.vehicleCode}").join(" • ")}',
            isDone: trip.vehicles.isNotEmpty,
            onTap: isPrimary
                ? () => VehiclePrioritySheet.show(context, trip)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildActiveShortcutsCard(
    BuildContext context, {
    required TripEntity trip,
    required bool isBos,
    required bool isPrimary,
  }) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pintasan Cepat Jalan',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _ShortcutChipButton(
                icon: Icons.swap_horiz,
                label: 'Pindah Mobil',
                onPressed: isPrimary
                    ? () => StockTransferSheet.show(context, trip)
                    : null,
              ),
              _ShortcutChipButton(
                icon: Icons.payments_outlined,
                label: 'Biaya Jalan',
                onPressed: () => context.push(AppRoutes.cashbook),
              ),
              _ShortcutChipButton(
                icon: Icons.broken_image_outlined,
                label: 'Rusak di Mobil',
                onPressed: isPrimary
                    ? () => TransitDamageSheet.show(context, trip)
                    : null,
              ),
              if (isBos)
                _ShortcutChipButton(
                  icon: Icons.warehouse_outlined,
                  label: 'Beli Gudang',
                  onPressed: isPrimary
                      ? () => context.push(AppRoutes.warehousePurchase)
                      : null,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context, {
    required TripEntity? trip,
    required TripPosMetrics? metrics,
    required bool isBos,
    required int pendingSync,
  }) {
    final stockPak = trip?.normalStockPakTotal ?? 0;
    final openingCash = trip?.openingCash ?? 0;
    final visitedCount = metrics?.visitedStoreCount ?? 0;
    final cashNew = metrics?.cashFromNewInvoices ?? 0;
    final cashOld = metrics?.cashFromOldReceivables ?? 0;
    final expenses = metrics?.totalExpenses ?? 0;
    final pendingTransfer = metrics?.pendingTransferCount ?? 0;
    final overdueStores = metrics?.overdueStoreCount ?? 0;
    final kasSetor = openingCash + cashNew + cashOld - expenses;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan Operasi Hari Ini',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBos ? 'Kas Wajib Setor (Tunai)' : 'Kas Jalan Fisik',
                  style: AppTypography.metadata(
                    context,
                    color: AppColors.primary,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                MoneyText(
                  amount: kasSetor,
                  style: AppTypography.numberLarge(
                    context,
                    color: AppColors.primary,
                  ).copyWith(fontSize: 22),
                ),
                if (isBos) ...[
                  const Divider(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Estimasi Laba Trip',
                        style: AppTypography.metadata(context),
                      ),
                      MoneyText(
                        amount: metrics?.estimatedProfit ?? 0,
                        color: (metrics?.estimatedProfit ?? 0) >= 0
                            ? AppColors.success
                            : AppColors.danger,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SummaryRow(label: 'Toko Dilayani', value: '$visitedCount toko'),
          const Divider(height: 18),
          _SummaryRow(label: 'Total Sisa Stok Armada', value: '$stockPak Pak'),
          if (isBos) ...[
            const Divider(height: 18),
            _SummaryRow(
              label: 'Transfer Perlu Validasi',
              value: '$pendingTransfer transfer',
            ),
            const Divider(height: 18),
            _SummaryRow(
              label: 'Piutang Jatuh Tempo',
              value: '$overdueStores toko',
            ),
          ] else ...[
            const Divider(height: 18),
            _SummaryRow(label: 'Antrean Kirim', value: '$pendingSync data'),
          ],
        ],
      ),
    );
  }
}

class _ChecklistTile extends StatelessWidget {
  const _ChecklistTile({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    required this.isDone,
    this.onTap,
  });

  final String stepNumber;
  final String title;
  final String subtitle;
  final bool isDone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDone ? AppColors.successBg : AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: isDone
                  ? const Icon(Icons.check, size: 18, color: AppColors.success)
                  : Text(
                      stepNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(subtitle, style: AppTypography.metadata(context)),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _ShortcutChipButton extends StatelessWidget {
  const _ShortcutChipButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        backgroundColor: AppColors.canvas,
        side: const BorderSide(color: AppColors.border),
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: AppTypography.metadata(context))),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              fontFeatures: AppTypography.tabular,
            ),
          ),
        ),
      ],
    );
  }
}
