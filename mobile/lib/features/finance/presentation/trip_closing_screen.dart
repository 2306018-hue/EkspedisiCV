import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/pdf/pdf_export_hub_sheet.dart';
import '../../../core/pdf/pdf_export_service.dart';
import '../../../core/router/app_router.dart';
import '../../cashbook/presentation/cashbook_providers.dart';
import '../../pos/presentation/pos_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/domain/stock_entities.dart';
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
          label: 'Kas Wajib Setor',
          value: formatRupiah(report.kasWajibSetor),
          isHighlighted: true,
        ),
        SummaryLine(
          label: 'Total BS (${report.totalBsQtyPak} Pak)',
          value: formatRupiah(report.totalBsReturnValue),
        ),
        SummaryLine(
          label: 'Hutang Toko (${report.storeDebts.length} toko)',
          value: formatRupiah(report.totalStoreDebtOutstanding),
        ),
        SummaryLine(
          label: 'Sisa Barang Tidak Keluar',
          value: '${report.totalRemainingPak} Pak',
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
                  _BsRecapWarehouseCard(report: report),
                  const SizedBox(height: AppSpacing.md),
                  _StoreDebtsClosingCard(report: report),
                  const SizedBox(height: AppSpacing.md),
                  _RemainingFleetStockClosingCard(report: report),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Ekspor / Cetak Laporan Akhir Trip (PDF)',
                    icon: Icons.summarize_outlined,
                    variant: AppButtonVariant.secondary,
                    onPressed: () => PdfExportService.exportTripClosingReportPdf(
                      report: report,
                      effectiveCommission: commissionRp,
                      effectiveNetProfit: netProfit,
                      noteOverride: _noteCtrl.text,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Pusat Ekspor PDF (Nota Toko & Muat Gudang)',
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
              _BsRecapWarehouseCard(report: report),
              const SizedBox(height: AppSpacing.md),
              _StoreDebtsClosingCard(report: report),
              const SizedBox(height: AppSpacing.md),
              _RemainingFleetStockClosingCard(report: report),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Ekspor / Cetak Laporan Akhir Trip (PDF)',
                icon: Icons.summarize_outlined,
                variant: AppButtonVariant.secondary,
                onPressed: () => PdfExportService.exportTripClosingReportPdf(
                  report: report,
                  effectiveCommission: report.crewCommission,
                  effectiveNetProfit: report.netProfit,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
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
          if (pendingSyncCount > 0) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '- Masih ada $pendingSyncCount data di antrean Status Kirim yang belum dikirim ke pusat.',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.warning,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => context.push(AppRoutes.syncDevice),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 34),
                    backgroundColor: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: AppColors.borderSoft),
                    ),
                  ),
                  child: const Text(
                    'Kirim Sekarang →',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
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
            label: '(+) Tunai Nota Baru',
            amount: report.cashNewInvoices,
            color: AppColors.success,
          ),
          const SizedBox(height: 6),
          _LineMoneyRow(
            label: '(+) Pelunasan Piutang Lama',
            amount: report.cashOldReceivables,
            color: report.cashOldReceivables < 0
                ? AppColors.danger
                : AppColors.success,
          ),
          const SizedBox(height: 6),
          _LineMoneyRow(
            label: '(-) Biaya Operasional Jalan',
            amount: -report.totalExpenses,
            color: AppColors.danger,
          ),
          const Divider(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Kas Wajib Setor',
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
            'Transfer bank pada trip ini: ${formatRupiah(report.confirmedTransferTotal)} Disetujui • ${formatRupiah(report.pendingTransferTotal)} Menunggu. Potongan BS, deposit toko, dan komisi kru tidak masuk kas fisik mobil.',
            style: AppTypography.metadata(context),
          ),
          if (noteController != null) ...[
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan selisih kas/stok (opsional)',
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
              const Expanded(
                child: Text(
                  'Laba Bersih Perjalanan',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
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
  const _BsRecapWarehouseCard({required this.report});
  final TripReconciliationReport report;

  @override
  Widget build(BuildContext context) {
    final items = report.bsDetailedItems;
    final bsRecap = report.bsRecap;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.assignment_return_outlined, color: AppColors.danger, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '3. Catatan Total Barang BS (Per Kemasan & Gudang)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Total BS (${report.totalBsQtyPak} Satuan/Pak)',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.danger,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                MoneyText(
                  amount: report.totalBsReturnValue,
                  color: AppColors.danger,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (items.isEmpty && bsRecap.isEmpty)
            Text(
              'Tidak ada retur BS dari toko pada perjalanan ini.',
              style: AppTypography.metadata(context),
            )
          else ...[
            if (items.isNotEmpty) ...[
              Text(
                'Rincian BS per Isi Kemasan (Urut dari Isi Terkecil):',
                style: AppTypography.metadata(context).copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StatusPill(
                                label: items[i].packSizeLabel,
                                tone: StatusTone.warning,
                                compact: true,
                              ),
                              StatusPill(
                                label: items[i].categoryName,
                                tone: StatusTone.danger,
                                compact: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            items[i].productName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${items[i].storeName} • Tujuan: ${items[i].warehouseName}',
                            style: AppTypography.metadata(context),
                          ),
                          if (items[i].notes != null &&
                              items[i].notes!.trim().isNotEmpty)
                            Text(
                              'Catatan: ${items[i].notes}',
                              style: AppTypography.metadata(context),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${items[i].qtyPak} Pak',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTypography.tabular,
                          ),
                        ),
                        MoneyText(
                          amount: items[i].totalValue,
                          color: AppColors.danger,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ],
            if (bsRecap.isNotEmpty) ...[
              const Divider(height: 22),
              Text(
                'Rekap Pemisahan per Gudang Tujuan Penebusan:',
                style: AppTypography.metadata(context).copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < bsRecap.length; i++) ...[
                if (i > 0) const Divider(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        bsRecap[i].warehouseName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${bsRecap[i].totalQtyPak} Pak • ${formatRupiah(bsRecap[i].totalValue)}',
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                          fontFeatures: AppTypography.tabular,
                        ),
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
          ],
        ],
      ),
    );
  }
}

class _StoreDebtsClosingCard extends StatelessWidget {
  const _StoreDebtsClosingCard({required this.report});
  final TripReconciliationReport report;

  @override
  Widget build(BuildContext context) {
    final debts = report.storeDebts;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '4. Catatan Hutang Tiap Toko',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: debts.isEmpty
                  ? AppColors.successBg
                  : AppColors.warningBg,
              borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
              border: Border.all(
                color: (debts.isEmpty ? AppColors.success : AppColors.warning)
                    .withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Total Hutang (${debts.length} toko)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: debts.isEmpty
                              ? AppColors.success
                              : AppColors.warning,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    MoneyText(
                      amount: report.totalStoreDebtOutstanding,
                      color: debts.isEmpty
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                  ],
                ),
                if (report.totalTripNewDebt > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Piutang baru timbul di trip ini: ${formatRupiah(report.totalTripNewDebt)}',
                    style: AppTypography.metadata(context).copyWith(
                      fontFeatures: AppTypography.tabular,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (debts.isEmpty)
            Text(
              'Tidak ada toko yang memiliki sisa hutang belum lunas.',
              style: AppTypography.metadata(context),
            )
          else
            for (var i = 0; i < debts.length; i++) ...[
              if (i > 0) const Divider(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            StatusPill(
                              label: debts[i].storeCode,
                              tone: StatusTone.primary,
                              compact: true,
                            ),
                            if (debts[i].hasOverdue)
                              const StatusPill(
                                label: 'Lewat Tempo',
                                tone: StatusTone.danger,
                                compact: true,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          debts[i].storeName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${debts[i].unpaidInvoiceCount} nota • Tempo: ${debts[i].nearestDueDate ?? "-"}',
                          style: AppTypography.metadata(context),
                        ),
                        if (debts[i].tripNewDebt > 0)
                          Text(
                            'Baru di trip ini: ${formatRupiah(debts[i].tripNewDebt)}',
                            style: AppTypography.metadata(
                              context,
                              color: AppColors.warning,
                            ).copyWith(fontFeatures: AppTypography.tabular),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Sisa Hutang',
                        style: AppTypography.metadata(context),
                      ),
                      MoneyText(
                        amount: debts[i].totalOutstandingDebt,
                        color: debts[i].hasOverdue
                            ? AppColors.danger
                            : AppColors.textPrimary,
                      ),
                    ],
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class _RemainingFleetStockClosingCard extends StatelessWidget {
  const _RemainingFleetStockClosingCard({required this.report});
  final TripReconciliationReport report;

  @override
  Widget build(BuildContext context) {
    final stocks = report.remainingStocks;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '5. Sisa Barang yang Tidak Keluar',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Sisa barang bagus di Mobil 1–3 pada akhir perjalanan. Otomatis ditarik menjadi stok awal pada perjalanan berikutnya.',
            style: AppTypography.metadata(context),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Total Sisa: ${report.totalRemainingPak} Pak (${stocks.length} produk)',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      fontFeatures: AppTypography.tabular,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                MoneyText(
                  amount: report.totalRemainingHppValue,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (stocks.isEmpty)
            Text(
              'Seluruh muatan barang terjual habis (0 sisa stok).',
              style: AppTypography.metadata(context),
            )
          else
            for (var i = 0; i < stocks.length; i++) ...[
              if (i > 0) const Divider(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            StatusPill(
                              label: stocks[i].productCode,
                              tone: StatusTone.primary,
                              compact: true,
                            ),
                            StatusPill(
                              label: 'Isi ${stocks[i].pakPerBal}/Bal',
                              tone: StatusTone.neutral,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          stocks[i].productName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final v in stocks[i].vehicleBreakdown)
                              StatusPill(
                                label:
                                    '${v.vehicleCode}: ${formatPakWithBal(v.qtyPak, stocks[i].pakPerBal)}',
                                tone: StatusTone.neutral,
                                compact: true,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatPakWithBal(
                          stocks[i].totalQtyPak,
                          stocks[i].pakPerBal,
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                      Text(
                        'HPP ${formatRupiah(stocks[i].hppValueTotal)}',
                        style: AppTypography.metadata(context).copyWith(
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ],
                  ),
                ],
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
