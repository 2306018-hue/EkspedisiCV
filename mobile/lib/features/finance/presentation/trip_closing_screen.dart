import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/pdf/pdf_export_hub_sheet.dart';
import '../../../core/router/app_router.dart';
import '../../cashbook/presentation/cashbook_providers.dart';
import '../../pos/presentation/pos_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/presentation/stock_providers.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_finance_repository.dart';
import '../domain/finance_entities.dart';
import 'finance_providers.dart';

class TripClosingScreen extends ConsumerWidget {
  const TripClosingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final openTrip = ref.watch(currentTripProvider).value;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          title: const Text('Rekonsiliasi & Tutup Trip'),
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'Trip Berjalan'),
              Tab(text: 'Riwayat Tertutup'),
            ],
          ),
        ),
        body: ResponsiveContent(
          child: TabBarView(
            children: [
              if (openTrip == null)
                EmptyStateView(
                  icon: Icons.fact_check_outlined,
                  title: 'Tidak Ada Trip Berjalan',
                  description:
                      'Buat perjalanan baru dari Beranda atau buka tab Riwayat Tertutup untuk melihat laporan trip yang sudah dikunci.',
                  actionLabel: 'Ke Beranda',
                  onAction: () => context.go(AppRoutes.home),
                )
              else
                _ActiveTripReconciliationTab(tripId: openTrip.id),
              const _ClosedTripsHistoryTab(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveTripReconciliationTab extends ConsumerStatefulWidget {
  const _ActiveTripReconciliationTab({required this.tripId});
  final int tripId;

  @override
  ConsumerState<_ActiveTripReconciliationTab> createState() =>
      _ActiveTripReconciliationTabState();
}

class _ActiveTripReconciliationTabState
    extends ConsumerState<_ActiveTripReconciliationTab> {
  String _commissionMode = 'rp'; // 'rp' | 'pct'
  final _commissionCtrl = TextEditingController(text: '0');
  final _noteCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _commissionCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _commissionCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  int _computeCommissionRp(TripReconciliationReport r) {
    final val = int.tryParse(_commissionCtrl.text.trim()) ?? 0;
    if (val <= 0) return 0;
    if (_commissionMode == 'rp') return val;
    final base = r.grossProfit > 0 ? r.grossProfit : 0;
    return (base * val / 100).round();
  }

  Future<void> _onCloseTrip(TripReconciliationReport report) async {
    final commissionRp = _computeCommissionRp(report);
    final finalNetProfit = report.netProfitBeforeCommission - commissionRp;
    final hasWarnings =
        report.pendingTransferCount > 0 || report.pendingSyncCount > 0;

    final warningLine = hasWarnings
        ? '\nPERHATIAN: Masih ada ${report.pendingTransferCount} transfer pending dan ${report.pendingSyncCount} data antrean kirim.'
        : '';

    final confirmed = await ConfirmBottomSheet.show(
      context,
      title: 'Tutup & Kunci ${report.tripCode}?',
      description:
          'Setelah ditutup, seluruh mutasi stok, nota POS, revisi, pindah mobil, dan biaya pada trip ini terkunci permanen. Pelunasan piutang & validasi transfer susulan tetap bisa berjalan tanpa mengubah Kas Wajib Setor laporan ini.$warningLine',
      confirmLabel: 'Tutup & Kunci Trip',
      isDangerous: true,
      summaryLines: [
        SummaryLine(
          label: 'Kas Wajib Setor (K)',
          value: formatRupiah(report.kasWajibSetor),
          isHighlighted: true,
        ),
        SummaryLine(
          label: 'Komisi Kru (di luar kas)',
          value: formatRupiah(commissionRp),
        ),
        SummaryLine(
          label: 'Laba Bersih Final',
          value: formatRupiah(finalNetProfit),
          isHighlighted: true,
        ),
      ],
    );
    if (!confirmed || !mounted) return;

    setState(() => _submitting = true);
    try {
      await ref.read(financeRepositoryProvider).closeTrip(
            tripId: report.tripId,
            crewCommission: commissionRp,
            reconciliationNote: _noteCtrl.text.trim(),
          );
      ref.invalidate(currentTripProvider);
      ref.invalidate(closedTripsProvider);
      ref.invalidate(currentTripReconciliationProvider);
      ref.invalidate(tripReconciliationByIdProvider(report.tripId));
      ref.invalidate(fleetStockProvider);
      ref.invalidate(tripTransfersProvider);
      ref.invalidate(tripInvoicesProvider);
      ref.invalidate(tripPosMetricsProvider);
      ref.invalidate(tripCashSummaryProvider);
      ref.invalidate(syncQueueProvider);
      ref.invalidate(appSessionProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Perjalanan ${report.tripCode} resmi ditutup dan dikunci permanen.',
            ),
          ),
        );
      }
    } on FinanceValidationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(tripReconciliationByIdProvider(widget.tripId));
    final isPrimary =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? false;

    return reportAsync.when(
      loading: () => const AppLoadingView(message: 'Menghitung rekonsiliasi...'),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat rekonsiliasi trip: $err',
        onRetry: () => ref.invalidate(tripReconciliationByIdProvider(widget.tripId)),
      ),
      data: (report) {
        final commissionRp = report.isClosed
            ? report.crewCommission
            : _computeCommissionRp(report);
        final netProfit = report.isClosed
            ? report.netProfit
            : (report.netProfitBeforeCommission - commissionRp);

        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  44,
                ),
                children: [
                  if (report.pendingTransferCount > 0 ||
                      report.pendingSyncCount > 0) ...[
                    _ClosingWarningsBanner(
                      pendingTransferCount: report.pendingTransferCount,
                      pendingSyncCount: report.pendingSyncCount,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _CashSetorSummaryCard(
                    report: report,
                    noteController: report.isClosed ? null : _noteCtrl,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _ProfitCommissionCard(
                    report: report,
                    effectiveCommission: commissionRp,
                    effectiveNetProfit: netProfit,
                    commissionMode: _commissionMode,
                    commissionCtrl: report.isClosed ? null : _commissionCtrl,
                    onModeChanged: (mode) => setState(() {
                      _commissionMode = mode;
                      _commissionCtrl.text = '0';
                    }),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _BsRecapWarehouseCard(bsRecap: report.bsRecap),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Pusat Ekspor PDF (Transaksi & Muat Gudang)',
                    icon: Icons.picture_as_pdf_outlined,
                    variant: AppButtonVariant.secondary,
                    onPressed: () => PdfExportHubSheet.show(
                      context,
                      tripId: report.tripId,
                      tripCode: report.tripCode,
                    ),
                  ),
                ],
              ),
            ),
            if (!report.isClosed)
              StickyBottomBar(
                summaryLeft: 'Kas Setor: ${formatRupiah(report.kasWajibSetor)}',
                summaryRight: 'Laba: ${formatRupiah(netProfit)}',
                primaryLabel: isPrimary
                    ? 'Tutup & Kunci Perjalanan'
                    : 'Mode Lihat (Terkunci)',
                primaryIcon: isPrimary
                    ? Icons.lock_outline
                    : Icons.visibility_outlined,
                isLoading: _submitting,
                onPressed: isPrimary ? () => _onCloseTrip(report) : null,
              ),
          ],
        );
      },
    );
  }
}

class _ClosedTripsHistoryTab extends ConsumerWidget {
  const _ClosedTripsHistoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final closedAsync = ref.watch(closedTripsProvider);

    return closedAsync.when(
      loading: () => const AppLoadingView(message: 'Memuat riwayat trip...'),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat riwayat trip tertutup: $err',
        onRetry: () => ref.invalidate(closedTripsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyStateView(
            icon: Icons.history_outlined,
            title: 'Belum Ada Perjalanan Tertutup',
            description:
                'Laporan perjalanan yang sudah ditutup dan dikunci permanen akan tersimpan di sini secara read-only.',
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            44,
          ),
          children: [
            ResponsiveGrid(
              children: [
                for (final item in items)
                  AppCard(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            _ClosedTripSnapshotScreen(tripId: item.tripId),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusPill(
                              label: item.tripCode,
                              tone: StatusTone.neutral,
                              icon: Icons.lock_outline,
                              compact: true,
                            ),
                            const Spacer(),
                            Text(
                              '${item.vehicleCount} Mobil',
                              style: AppTypography.metadata(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Ditutup: ${item.closedAt.substring(0, 16).replaceAll("T", " ")}',
                          style: AppTypography.metadata(context),
                        ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Kas Wajib Setor',
                                  style: AppTypography.metadata(context),
                                ),
                                MoneyText(amount: item.kasWajibSetor),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Laba Bersih',
                                  style: AppTypography.metadata(context),
                                ),
                                MoneyText(
                                  amount: item.netProfit,
                                  color: item.netProfit >= 0
                                      ? AppColors.success
                                      : AppColors.danger,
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
    );
  }
}

class _ClosedTripSnapshotScreen extends ConsumerWidget {
  const _ClosedTripSnapshotScreen({required this.tripId});
  final int tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(tripReconciliationByIdProvider(tripId));

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Arsip Laporan Trip (Terkunci)')),
      body: ResponsiveContent(
        child: reportAsync.when(
          loading: () => const AppLoadingView(),
          error: (err, _) => AppErrorView(
            message: 'Gagal memuat arsip trip: $err',
            onRetry: () => ref.invalidate(tripReconciliationByIdProvider(tripId)),
          ),
          data: (report) => ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              44,
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${report.tripCode} berstatus Terkunci Permanen. Pelunasan piutang atau validasi transfer pasca-penutupan tidak mengubah angka Kas Wajib Setor di arsip ini.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _CashSetorSummaryCard(report: report),
              const SizedBox(height: AppSpacing.md),
              _ProfitCommissionCard(
                report: report,
                effectiveCommission: report.crewCommission,
                effectiveNetProfit: report.netProfit,
                commissionMode: 'rp',
              ),
              const SizedBox(height: AppSpacing.md),
              _BsRecapWarehouseCard(bsRecap: report.bsRecap),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Pusat Ekspor PDF Trip Ini',
                icon: Icons.picture_as_pdf_outlined,
                variant: AppButtonVariant.secondary,
                onPressed: () => PdfExportHubSheet.show(
                  context,
                  tripId: report.tripId,
                  tripCode: report.tripCode,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClosingWarningsBanner extends StatelessWidget {
  const _ClosingWarningsBanner({
    required this.pendingTransferCount,
    required this.pendingSyncCount,
  });

  final int pendingTransferCount;
  final int pendingSyncCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.warning, size: 20),
              SizedBox(width: 8),
              Text(
                'Pengingat Sebelum Tutup Trip',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (pendingTransferCount > 0)
            Text(
              '• Masih ada $pendingTransferCount transfer bank menunggu validasi di tab Transaksi -> Transfer.',
              style: const TextStyle(fontSize: 12.5, color: AppColors.warning),
            ),
          if (pendingSyncCount > 0)
            Text(
              '• Masih ada $pendingSyncCount data di antrean Status Kirim yang belum dikirim ke pusat.',
              style: const TextStyle(fontSize: 12.5, color: AppColors.warning),
            ),
        ],
      ),
    );
  }
}

class _CashSetorSummaryCard extends StatelessWidget {
  const _CashSetorSummaryCard({
    required this.report,
    this.noteController,
  });

  final TripReconciliationReport report;
  final TextEditingController? noteController;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '1. Ringkasan Kas Wajib Setor',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _LineMoneyRow(label: 'Uang Jalan / Kas Awal', amount: report.openingCash),
          const SizedBox(height: 6),
          _LineMoneyRow(
            label: '(+) Tunai Nota Baru (T_baru)',
            amount: report.cashNewInvoices,
            color: AppColors.success,
          ),
          const SizedBox(height: 6),
          _LineMoneyRow(
            label: '(+) Pelunasan Piutang Lama (T_lama)',
            amount: report.cashOldReceivables,
            color: report.cashOldReceivables < 0
                ? AppColors.danger
                : AppColors.success,
          ),
          const SizedBox(height: 6),
          _LineMoneyRow(
            label: '(-) Biaya Operasional Jalan (E)',
            amount: -report.totalExpenses,
            color: AppColors.danger,
          ),
          const Divider(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Kas Wajib Setor (K)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              MoneyText(
                amount: report.kasWajibSetor,
                color: AppColors.primary,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Transfer bank, potongan BS, deposit toko, dan komisi kru tidak masuk hitungan kas fisik di mobil.',
            style: AppTypography.metadata(context),
          ),
          if (noteController != null) ...[
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan Selisih Fisik Kas / Stok (Opsional)',
                hintText: 'Contoh: Uang fisik sesuai, selisih 1 pak susut...',
              ),
            ),
          ] else if (report.reconciliationNote != null &&
              report.reconciliationNote!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Catatan Rekonsiliasi: ${report.reconciliationNote}',
              style: AppTypography.metadata(context).copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfitCommissionCard extends StatelessWidget {
  const _ProfitCommissionCard({
    required this.report,
    required this.effectiveCommission,
    required this.effectiveNetProfit,
    required this.commissionMode,
    this.commissionCtrl,
    this.onModeChanged,
  });

  final TripReconciliationReport report;
  final int effectiveCommission;
  final int effectiveNetProfit;
  final String commissionMode;
  final TextEditingController? commissionCtrl;
  final ValueChanged<String>? onModeChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '2. Ringkasan Laba & Komisi Kru',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _LineMoneyRow(label: 'Omzet Penjualan Kotor', amount: report.grossRevenue),
          const SizedBox(height: 6),
          _LineMoneyRow(
            label: '(-) Total HPP Barang Terjual',
            amount: -report.totalHpp,
          ),
          const SizedBox(height: 6),
          _LineMoneyRow(
            label: 'Laba Kotor Barang',
            amount: report.grossProfit,
            isBold: true,
          ),
          const SizedBox(height: 6),
          _LineMoneyRow(
            label: '(+/-) Selisih Penebusan BS Gudang',
            amount: report.bsVarianceTotal,
            color: report.bsVarianceTotal >= 0
                ? AppColors.success
                : AppColors.danger,
          ),
          const SizedBox(height: 6),
          _LineMoneyRow(
            label: '(-) Biaya Operasional Jalan',
            amount: -report.totalExpenses,
            color: AppColors.danger,
          ),
          const Divider(height: 18),
          if (commissionCtrl != null && onModeChanged != null) ...[
            Text(
              'Input Komisi Kru (dibayar Bos di luar kas perjalanan)',
              style: AppTypography.metadata(context),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('Nominal Rp'),
                  selected: commissionMode == 'rp',
                  onSelected: (_) => onModeChanged!('rp'),
                  selectedColor: AppColors.primaryContainer,
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('% Laba Kotor'),
                  selected: commissionMode == 'pct',
                  onSelected: (_) => onModeChanged!('pct'),
                  selectedColor: AppColors.primaryContainer,
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: commissionCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: commissionMode == 'rp'
                    ? 'Komisi Kru (Rp)'
                    : 'Persentase Komisi (% dari Laba Kotor)',
                prefixText: commissionMode == 'rp' ? 'Rp ' : null,
                suffixText: commissionMode == 'pct' ? '%' : null,
              ),
            ),
            const SizedBox(height: 6),
          ],
          _LineMoneyRow(
            label: '(-) Komisi Kru',
            amount: -effectiveCommission,
            color: AppColors.danger,
          ),
          const Divider(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Laba Bersih Perjalanan',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              MoneyText(
                amount: effectiveNetProfit,
                color: effectiveNetProfit >= 0
                    ? AppColors.success
                    : AppColors.danger,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Info Tambahan — Nilai Retur BS Toko: ${formatRupiah(report.totalBsReturnValue)} • Susut/Rusak di Mobil (HPP): ${formatRupiah(report.transitDamageCost)}',
            style: AppTypography.metadata(context),
          ),
        ],
      ),
    );
  }
}

class _BsRecapWarehouseCard extends StatelessWidget {
  const _BsRecapWarehouseCard({required this.bsRecap});
  final List<BsWarehouseRecapGroup> bsRecap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warehouse_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '3. Pemisahan BS per Gudang Tujuan',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Barang BS dipisahkan berdasarkan gudang asal/tujuan untuk ditebus pada perjalanan berikutnya (tidak masuk stok normal).',
            style: AppTypography.metadata(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (bsRecap.isEmpty)
            Text(
              'Tidak ada retur BS dari toko pada perjalanan ini.',
              style: AppTypography.metadata(context),
            )
          else
            for (var i = 0; i < bsRecap.length; i++) ...[
              if (i > 0) const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      bsRecap[i].warehouseName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '${bsRecap[i].totalQtyPak} Pak • ${formatRupiah(bsRecap[i].totalValue)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      fontFeatures: AppTypography.tabular,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final cat in bsRecap[i].categories)
                Padding(
                  padding: const EdgeInsets.only(left: 10, top: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '• ${cat.categoryName}',
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.metadata(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${cat.qtyPak} Pak (${formatRupiah(cat.totalValue)})',
                        style: AppTypography.metadata(context).copyWith(
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
        ],
      ),
    );
  }
}

class _LineMoneyRow extends StatelessWidget {
  const _LineMoneyRow({
    required this.label,
    required this.amount,
    this.color,
    this.isBold = false,
  });

  final String label;
  final int amount;
  final Color? color;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: isBold
                ? const TextStyle(fontWeight: FontWeight.w700)
                : AppTypography.metadata(context),
          ),
        ),
        MoneyText(
          amount: amount,
          color: color ?? AppColors.textPrimary,
        ),
      ],
    );
  }
}
