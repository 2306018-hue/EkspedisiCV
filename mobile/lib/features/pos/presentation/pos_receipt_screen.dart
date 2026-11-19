import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/hardware/hardware_services.dart';
import '../../../core/pdf/pdf_export_service.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/domain/stock_entities.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_pos_repository.dart';
import '../domain/pos_entities.dart';
import 'invoice_revision_sheet.dart';
import 'pos_providers.dart';

class PosReceiptScreen extends ConsumerWidget {
  const PosReceiptScreen({super.key, required this.invoiceId});

  final int invoiceId;

  String _formatShareText(InvoiceReceiptData r) {
    final buf = StringBuffer();
    buf.writeln('CV MADI JAYA — LELES, GARUT');
    buf.writeln('Nota: ${r.invoiceNo}');
    buf.writeln('Toko: ${r.storeName} (${r.storeCode})');
    buf.writeln('--------------------------------');
    for (final item in r.items) {
      buf.writeln(item.productName);
      buf.writeln(
        '  ${formatPakWithBal(item.qtyPakTotal, item.pakPerBal)} x ${formatRupiah(item.sellPricePak)} = ${formatRupiah(item.subtotal)}',
      );
    }
    buf.writeln('--------------------------------');
    buf.writeln('Total Belanja : ${formatRupiah(r.grossTotal)}');
    if (r.bsDeductionTotal > 0) {
      buf.writeln('Potongan BS   : -${formatRupiah(r.bsDeductionTotal)}');
    }
    if (r.depositUsed > 0) {
      buf.writeln('Pakai Deposit : -${formatRupiah(r.depositUsed)}');
    }
    buf.writeln('Tagihan Bersih: ${formatRupiah(r.netPayable)}');
    if (r.paymentMethod == 'bank_transfer') {
      buf.writeln('Bayar: Transfer Bank (Menunggu Validasi Bos)');
    } else if (r.paidAmount > 0) {
      buf.writeln('Tunai Diterima: ${formatRupiah(r.cashReceived)}');
      if (r.changeAmount > 0) {
        buf.writeln('Kembalian     : ${formatRupiah(r.changeAmount)}');
      }
    }
    if (r.revisionCashRefund > 0) {
      buf.writeln('Kembali Revisi: ${formatRupiah(r.revisionCashRefund)}');
    }
    if (r.remainingDebt > 0) {
      buf.writeln('Sisa Piutang  : ${formatRupiah(r.remainingDebt)}');
      if (r.dueDate != null) {
        buf.writeln('Jatuh Tempo   : ${r.dueDate}');
      }
    }
    if (r.excessToDeposit > 0) {
      buf.writeln('Masuk Deposit : ${formatRupiah(r.excessToDeposit)}');
    }
    buf.writeln('Terima kasih atas kerjasamanya.');
    return buf.toString();
  }

  Future<void> _openThermalPrintSheet(
    BuildContext context,
    WidgetRef ref,
    InvoiceReceiptData r,
  ) async {
    final outcome = await ref.read(receiptPrinterServiceProvider).printReceipt(
          context,
          receipt: r,
          formattedReceiptText: _formatShareText(r),
        );

    if (outcome.printed) {
      await ref.read(posRepositoryProvider).markInvoicePrinted(r.invoiceId);
      ref.invalidate(invoiceReceiptProvider(r.invoiceId));
      ref.invalidate(tripInvoicesProvider);
      if (context.mounted && outcome.message != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(outcome.message!)),
        );
      }
      return;
    }

    if (outcome.failed && context.mounted && outcome.message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.danger,
          content: Text(outcome.message!),
        ),
      );
    }
  }

  Future<void> _shareFallback(
    BuildContext context,
    InvoiceReceiptData r,
  ) async {
    final text = _formatShareText(r);
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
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
              const StatusPill(
                label: 'Teks Nota Disalin — Siap Tempel ke WhatsApp',
                tone: StatusTone.success,
                icon: Icons.check_circle_outline,
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                  border: Border.all(color: AppColors.border),
                ),
                child: SelectableText(
                  text,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Tutup',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openRevisionHistorySheet(
    BuildContext context,
    WidgetRef ref,
    int invoiceId,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _RevisionHistorySheet(invoiceId: invoiceId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receiptAsync = ref.watch(invoiceReceiptProvider(invoiceId));
    final shellState = ref.watch(appSessionProvider).value;
    final trip = ref.watch(currentTripProvider).value;
    final canRevise = (shellState?.isPrimaryWriter ?? false) &&
        trip != null &&
        trip.isActive;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text(
          'Nota Penjualan',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text(
              'Selesai',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: receiptAsync.when(
        loading: () => const AppLoadingView(message: 'Memuat nota...'),
        error: (err, _) => AppErrorView(
          message: 'Gagal memuat nota: $err',
          onRetry: () => ref.invalidate(invoiceReceiptProvider(invoiceId)),
        ),
        data: (r) {
          if (r == null) {
            return const EmptyStateView(
              icon: Icons.receipt_long_outlined,
              title: 'Nota Tidak Ditemukan',
              description: 'Data nota tidak tersedia.',
            );
          }

          return ResponsiveContent(
            maxWidth: 520,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          MadiJayaLogo(size: 34),
                          SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CV MADI JAYA',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                              Text(
                                'Distribusi Snack • Leles, Kab. Garut',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              r.invoiceNo,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusPill(
                            label: r.paymentMethod == 'bank_transfer'
                                ? 'Menunggu Validasi'
                                : r.paymentStatus == 'paid'
                                    ? 'Lunas'
                                    : r.paymentStatus == 'partial'
                                        ? 'Sebagian'
                                        : 'Piutang',
                            tone: r.paymentStatus == 'paid'
                                ? StatusTone.success
                                : StatusTone.warning,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Toko: ${r.storeName} (${r.storeCode})',
                        style: AppTypography.metadata(context),
                      ),
                      if (r.printedAt != null || r.isRevised) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (r.printedAt != null)
                              const StatusPill(
                                label: 'Sudah Dicetak',
                                tone: StatusTone.primary,
                                compact: true,
                                icon: Icons.print_outlined,
                              ),
                            if (r.isRevised)
                              const StatusPill(
                                label: 'Direvisi',
                                tone: StatusTone.warning,
                                compact: true,
                                icon: Icons.edit_note,
                              ),
                          ],
                        ),
                      ],
                      const Divider(height: 20),
                      for (final item in r.items) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.productName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${formatPakWithBal(item.qtyPakTotal, item.pakPerBal)} x ${formatRupiah(item.sellPricePak)}',
                                    style: AppTypography.metadata(context)
                                        .copyWith(
                                          fontFeatures: AppTypography.tabular,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            MoneyText(amount: item.subtotal),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (r.bsItems.isNotEmpty) ...[
                        const Divider(height: 16),
                        const Text(
                          'Retur BS:',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        for (final bs in r.bsItems)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${bs.categoryName} (${bs.qtyPak}x)',
                                style: AppTypography.metadata(context),
                              ),
                              MoneyText(
                                amount: bs.subtotalValue,
                                color: AppColors.danger,
                              ),
                            ],
                          ),
                      ],
                      const Divider(height: 20),
                      _ReceiptLine(label: 'Total Belanja', amount: r.grossTotal),
                      if (r.bsDeductionTotal > 0)
                        _ReceiptLine(
                          label: 'Potongan BS',
                          amount: -r.bsDeductionTotal,
                          color: AppColors.danger,
                        ),
                      if (r.depositUsed > 0)
                        _ReceiptLine(
                          label: 'Pakai Deposit',
                          amount: -r.depositUsed,
                          color: AppColors.success,
                        ),
                      const Divider(height: 16),
                      _ReceiptLine(
                        label: 'Tagihan Bersih',
                        amount: r.netPayable,
                        color: AppColors.primary,
                        bold: true,
                      ),
                      if (r.paymentMethod == 'cash' && r.cashReceived > 0) ...[
                        _ReceiptLine(
                          label: 'Tunai Diterima',
                          amount: r.cashReceived,
                        ),
                        if (r.changeAmount > 0)
                          _ReceiptLine(
                            label: 'Kembalian',
                            amount: r.changeAmount,
                            color: AppColors.success,
                          ),
                      ],
                      if (r.revisionCashRefund > 0)
                        _ReceiptLine(
                          label: 'Pengembalian Kas Revisi',
                          amount: r.revisionCashRefund,
                          color: AppColors.warning,
                        ),
                      if (r.remainingDebt > 0) ...[
                        _ReceiptLine(
                          label: 'Sisa Piutang',
                          amount: r.remainingDebt,
                          color: AppColors.danger,
                        ),
                        if (r.dueDate != null)
                          Text(
                            'Jatuh Tempo: ${r.dueDate}',
                            textAlign: TextAlign.right,
                            style: AppTypography.metadata(context),
                          ),
                      ],
                      if (r.excessToDeposit > 0)
                        _ReceiptLine(
                          label: 'Kelebihan BS → Deposit Toko',
                          amount: r.excessToDeposit,
                          color: AppColors.success,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: r.printedAt == null
                      ? 'Cetak Printer Termal'
                      : 'Cetak Ulang Nota',
                  icon: Icons.print_outlined,
                  onPressed: () => _openThermalPrintSheet(context, ref, r),
                ),
                const SizedBox(height: AppSpacing.xs),
                AppButton(
                  label: 'Unduh / Cetak PDF',
                  icon: Icons.picture_as_pdf_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => PdfExportService.exportStoreInvoicePdf(r),
                ),
                const SizedBox(height: AppSpacing.xs),
                AppButton(
                  label: 'Bagikan Nota (WA / Salin Teks)',
                  icon: Icons.share_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => _shareFallback(context, r),
                ),
                if (r.isRevised) ...[
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Lihat Riwayat Revisi',
                    icon: Icons.history,
                    variant: AppButtonVariant.secondary,
                    onPressed: () =>
                        _openRevisionHistorySheet(context, ref, r.invoiceId),
                  ),
                ],
                if (canRevise && r.tripId == trip.id) ...[
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Revisi Nota (Alasan Wajib)',
                    icon: Icons.edit_note,
                    variant: AppButtonVariant.secondary,
                    onPressed: () async {
                      final ok = await InvoiceRevisionSheet.show(context, r);
                      if (ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Revisi nota tersimpan & stok disesuaikan.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ReceiptLine extends StatelessWidget {
  const _ReceiptLine({
    required this.label,
    required this.amount,
    this.color,
    this.bold = false,
  });

  final String label;
  final int amount;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: bold
                  ? const TextStyle(fontWeight: FontWeight.w700)
                  : AppTypography.metadata(context),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amount < 0
                ? '-${formatRupiah(amount.abs())}'
                : formatRupiah(amount),
            style: AppTypography.numberMedium(context, color: color),
          ),
        ],
      ),
    );
  }
}

class _RevisionHistorySheet extends ConsumerWidget {
  const _RevisionHistorySheet({required this.invoiceId});

  final int invoiceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(invoiceRevisionsProvider(invoiceId));

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: logsAsync.when(
          loading: () => const AppLoadingView(message: 'Memuat riwayat revisi...'),
          error: (err, _) => AppErrorView(
            message: 'Gagal memuat riwayat revisi: $err',
            onRetry: () => ref.invalidate(invoiceRevisionsProvider(invoiceId)),
          ),
          data: (logs) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Riwayat Revisi Nota',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (logs.isEmpty)
                Text(
                  'Belum ada catatan audit revisi.',
                  style: AppTypography.metadata(context),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final log in logs) ...[
                        AppCard(
                          backgroundColor: AppColors.canvas,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    log.actorName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  StatusPill(
                                    label: 'Revisi',
                                    tone: StatusTone.warning,
                                    compact: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Alasan: ${log.reason}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Belanja: ${formatRupiah(log.beforeGross)} → ${formatRupiah(log.afterGross)}',
                                style: AppTypography.metadata(context).copyWith(
                                  fontFeatures: AppTypography.tabular,
                                ),
                              ),
                              Text(
                                'Tagihan Bersih: ${formatRupiah(log.beforeNet)} → ${formatRupiah(log.afterNet)}',
                                style: AppTypography.metadata(
                                  context,
                                  color: AppColors.primary,
                                ).copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: AppTypography.tabular,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Tutup',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
