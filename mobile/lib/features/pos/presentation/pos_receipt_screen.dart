import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/hardware/hardware_services.dart';
import '../../../core/pdf/pdf_export_service.dart';
import '../../shell/app_session_provider.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_pos_repository.dart';
import '../domain/pos_entities.dart';
import 'invoice_revision_sheet.dart';
import 'pos_providers.dart';
import 'thermal_receipt_widget.dart';

class PosReceiptScreen extends ConsumerWidget {
  const PosReceiptScreen({super.key, required this.invoiceId});

  final int invoiceId;

  String _formatShareText(InvoiceReceiptData r) => buildThermalReceiptText32(r);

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

          final isWideTablet = isWideTabletLayout(context);
          final actionButtons = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton(
                label: r.printedAt == null
                    ? 'Cetak Printer Termal'
                    : 'Cetak Ulang Nota',
                icon: Icons.print_outlined,
                onPressed: () => _openThermalPrintSheet(context, ref, r),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Unduh PDF',
                      icon: Icons.picture_as_pdf_outlined,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => PdfExportService.exportStoreInvoicePdf(r),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: AppButton(
                      label: 'Bagikan WA',
                      icon: Icons.share_outlined,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => _shareFallback(context, r),
                    ),
                  ),
                ],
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
                Center(
                  child: TextButton.icon(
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
                    icon: const Icon(Icons.edit_note, size: 18),
                    label: const Text(
                      'Revisi Nota (Alasan Wajib)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          );

          if (isWideTablet) {
            return ResponsiveContent(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 6,
                        child: ThermalReceiptPreview(receipt: r),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        flex: 5,
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Aksi Nota Penjualan',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Struk di samping identik dengan hasil cetak printer termal 58mm.',
                                style: AppTypography.metadata(context),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              actionButtons,
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }

          return ResponsiveContent(
            maxWidth: 520,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                ThermalReceiptPreview(receipt: r),
                const SizedBox(height: AppSpacing.lg),
                actionButtons,
              ],
            ),
          );
        },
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
