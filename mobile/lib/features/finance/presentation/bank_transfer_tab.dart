import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../cashbook/presentation/cashbook_providers.dart';
import '../../pos/presentation/pos_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../stores/presentation/store_providers.dart';
import '../data/local_finance_repository.dart';
import '../domain/finance_entities.dart';
import 'finance_providers.dart';

class BankTransferTab extends ConsumerWidget {
  const BankTransferTab({super.key});

  void _invalidateFinanceRefs(WidgetRef ref, int storeId, int invoiceId) {
    ref.invalidate(bankTransfersProvider);
    ref.invalidate(allReceivablesProvider);
    ref.invalidate(tripInvoicesProvider);
    ref.invalidate(invoiceReceiptProvider(invoiceId));
    ref.invalidate(storesProvider);
    ref.invalidate(storeDetailProvider(storeId));
    ref.invalidate(storeHistoryProvider(storeId));
    ref.invalidate(tripCashSummaryProvider);
    ref.invalidate(tripPosMetricsProvider);
    ref.invalidate(currentTripReconciliationProvider);
    ref.invalidate(syncQueueProvider);
    ref.invalidate(appSessionProvider);
  }

  Future<void> _onApprove(
    BuildContext context,
    WidgetRef ref,
    BankTransferItem item,
  ) async {
    if (item.wouldCollide) {
      await _openCollisionResolutionSheet(context, ref, item);
      return;
    }

    final confirmed = await ConfirmBottomSheet.show(
      context,
      title: 'Setujui Transfer Bank?',
      description:
          'Piutang toko berkurang sebesar nominal transfer tanpa menambah kas fisik kendaraan.${item.isClosedTrip ? "\nCatatan: Nota ini berasal dari perjalanan tertutup; laporan kas trip lama yang terkunci tidak diubah." : ""}',
      confirmLabel: 'Setujui Transfer',
      summaryLines: [
        SummaryLine(label: 'Toko', value: item.storeName),
        SummaryLine(label: 'Nota', value: item.invoiceNo),
        SummaryLine(
          label: 'Nominal Transfer',
          value: formatRupiah(item.amount),
          isHighlighted: true,
        ),
        SummaryLine(
          label: 'Sisa Tagihan Saat Ini',
          value: formatRupiah(item.remainingDebt),
        ),
      ],
    );
    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(financeRepositoryProvider).approveBankTransfer(
            paymentId: item.paymentId,
          );
      _invalidateFinanceRefs(ref, item.storeId, item.invoiceId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Transfer disetujui & piutang diperbarui (kas fisik tidak berubah).',
            ),
          ),
        );
      }
    } on TransferCollisionException catch (collision) {
      if (context.mounted) {
        await _openCollisionResolutionSheet(
          context,
          ref,
          item,
          excessOverride: collision.excessAmount,
        );
      }
    } on FinanceValidationException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _openCollisionResolutionSheet(
    BuildContext context,
    WidgetRef ref,
    BankTransferItem item, {
    int? excessOverride,
  }) async {
    final excess = excessOverride ?? item.excessIfApproved;
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _TransferCollisionSheet(item: item, excessAmount: excess),
    );
    if (res == true) {
      _invalidateFinanceRefs(ref, item.storeId, item.invoiceId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Bentrok pembayaran selesai & dicatat ke log audit.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _onReject(
    BuildContext context,
    WidgetRef ref,
    BankTransferItem item,
  ) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _RejectTransferSheet(item: item),
    );
    if (reason == null || !context.mounted) return;

    try {
      await ref.read(financeRepositoryProvider).rejectBankTransfer(
            paymentId: item.paymentId,
            reason: reason,
          );
      _invalidateFinanceRefs(ref, item.storeId, item.invoiceId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transfer ditandai Ditolak.')),
        );
      }
    } on FinanceValidationException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedFilter = ref.watch(transferStatusFilterProvider);
    final transfersAsync = ref.watch(bankTransfersProvider);
    final isPrimary =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? false;

    const filters = ['Menunggu', 'Disetujui', 'Ditolak'];

    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < filters.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(filters[i]),
                    selected: filters[i] == selectedFilter,
                    onSelected: (_) => ref
                        .read(transferStatusFilterProvider.notifier)
                        .select(filters[i]),
                    selectedColor: AppColors.primaryContainer,
                    backgroundColor: AppColors.canvas,
                    side: BorderSide(
                      color: filters[i] == selectedFilter
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: filters[i] == selectedFilter
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: transfersAsync.when(
            loading: () => const AppLoadingView(),
            error: (err, _) => AppErrorView(
              message: 'Gagal memuat daftar transfer bank: $err',
              onRetry: () => ref.invalidate(bankTransfersProvider),
            ),
            data: (items) {
              if (items.isEmpty) {
                return EmptyStateView(
                  icon: Icons.account_balance_outlined,
                  title: 'Tidak Ada Transfer $selectedFilter',
                  description: selectedFilter == 'Menunggu'
                      ? 'Transfer bank dari toko (pembayaran nota atau piutang) akan tampil di sini untuk divalidasi oleh Bos.'
                      : 'Belum ada riwayat transfer dengan status $selectedFilter.',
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
                          onTap: () =>
                              context.push('/pos/receipt/${item.invoiceId}'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  StatusPill(
                                    label: item.invoiceNo,
                                    tone: StatusTone.primary,
                                    compact: true,
                                  ),
                                  StatusPill(
                                    label: item.isClosedTrip
                                        ? '${item.tripCode} (Tertutup)'
                                        : item.tripCode,
                                    tone: item.isClosedTrip
                                        ? StatusTone.neutral
                                        : StatusTone.success,
                                    compact: true,
                                  ),
                                  StatusPill(
                                    label: switch (item.validationStatus) {
                                      'confirmed' => 'Disetujui',
                                      'rejected' => 'Ditolak',
                                      _ => 'Menunggu',
                                    },
                                    tone: switch (item.validationStatus) {
                                      'confirmed' => StatusTone.success,
                                      'rejected' => StatusTone.danger,
                                      _ => StatusTone.warning,
                                    },
                                    compact: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                item.storeName,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${item.paymentScope == "old_receivable" ? "Pelunasan Piutang" : "Pembayaran Nota Baru"} • ${item.createdAt.substring(0, 16).replaceAll("T", " ")}',
                                style: AppTypography.metadata(context),
                              ),
                              const Divider(height: 16),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Nominal Transfer',
                                        style: AppTypography.metadata(context),
                                      ),
                                      MoneyText(amount: item.amount),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Tagihan / Terbayar',
                                        style: AppTypography.metadata(context),
                                      ),
                                      Text(
                                        '${formatRupiah(item.invoiceNetPayable)} / ${formatRupiah(item.invoicePaidAmount)}',
                                        style: AppTypography.metadata(context)
                                            .copyWith(
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: AppTypography.tabular,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              if (item.wouldCollide) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.dangerBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppColors.danger.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.warning_amber_rounded,
                                        size: 18,
                                        color: AppColors.danger,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Bentrok Pembayaran: Nota sudah terbayar tunai/sebelumnya. Menyetujui transfer ini menimbulkan kelebihan ${formatRupiah(item.excessIfApproved)}.',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.danger,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (item.validationStatus == 'pending') ...[
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  children: [
                                    Expanded(
                                      child: AppButton(
                                        label: 'Tolak',
                                        variant: AppButtonVariant.danger,
                                        onPressed: isPrimary
                                            ? () => _onReject(
                                                  context,
                                                  ref,
                                                  item,
                                                )
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: AppButton(
                                        label: item.wouldCollide
                                            ? 'Selesaikan'
                                            : 'Setujui',
                                        onPressed: isPrimary
                                            ? () => _onApprove(
                                                  context,
                                                  ref,
                                                  item,
                                                )
                                            : null,
                                      ),
                                    ),
                                  ],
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

class _TransferCollisionSheet extends ConsumerStatefulWidget {
  const _TransferCollisionSheet({
    required this.item,
    required this.excessAmount,
  });

  final BankTransferItem item;
  final int excessAmount;

  @override
  ConsumerState<_TransferCollisionSheet> createState() =>
      _TransferCollisionSheetState();
}

class _TransferCollisionSheetState
    extends ConsumerState<_TransferCollisionSheet> {
  String _resolution = 'store_deposit';
  final _reasonCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  static const _quickReasons = [
    'Toko terlanjur bayar tunai ke Kru dan juga transfer',
    'Kelebihan transfer masuk konfirmasi rekening',
    'Pelunasan ganda saat offline sebelum validasi',
  ];

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(financeRepositoryProvider).approveBankTransfer(
            paymentId: widget.item.paymentId,
            collisionResolution: _resolution,
            collisionReason: _reasonCtrl.text.trim(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } on FinanceValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal memproses penyelesaian bentrok: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Penyelesaian Bentrok Pembayaran',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Nota ${widget.item.invoiceNo} (${widget.item.storeName}) sudah menerima pembayaran tunai nyata sehingga catatan tunai TIDAK dihapus. Pilih perlakuan untuk kelebihan bayar sebesar ${formatRupiah(widget.excessAmount)}:',
                style: AppTypography.metadata(context),
              ),
              const SizedBox(height: AppSpacing.md),
              RadioGroup<String>(
                groupValue: _resolution,
                onChanged: (v) {
                  if (v != null) setState(() => _resolution = v);
                },
                child: Column(
                  children: [
                    RadioListTile<String>(
                      value: 'store_deposit',
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Jadikan Deposit Toko',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Menambah saldo kredit ${widget.item.storeName} untuk belanja berikutnya. Kas fisik mobil tidak berubah.',
                        style: AppTypography.metadata(context),
                      ),
                    ),
                    RadioListTile<String>(
                      value: 'cash_refund',
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Pengembalian Dana Tunai (Refund)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Mencatat pengembalian kas sebesar ${formatRupiah(widget.excessAmount)} ke toko (mengurangi tunai bersih pelunasan piutang).',
                        style: AppTypography.metadata(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in _quickReasons)
                    ActionChip(
                      label: Text(r, style: const TextStyle(fontSize: 12)),
                      onPressed: () => setState(() => _reasonCtrl.text = r),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Alasan Penyelesaian (Wajib)',
                  hintText: 'Jelaskan alasan kelebihan bayar...',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Simpan & Selesaikan Bentrok',
                isLoading: _submitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RejectTransferSheet extends StatefulWidget {
  const _RejectTransferSheet({required this.item});
  final BankTransferItem item;

  @override
  State<_RejectTransferSheet> createState() => _RejectTransferSheetState();
}

class _RejectTransferSheetState extends State<_RejectTransferSheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tolak Transfer ${widget.item.invoiceNo}?',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Nominal ${formatRupiah(widget.item.amount)} dari ${widget.item.storeName} tidak jadi memotong piutang.',
              style: AppTypography.metadata(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final r in const [
                  'Mutasi rekening belum masuk',
                  'Nominal transfer tidak sesuai nota',
                  'Bukti transfer dibatalkan toko',
                ])
                  ActionChip(
                    label: Text(r, style: const TextStyle(fontSize: 12)),
                    onPressed: () => setState(() => _ctrl.text = r),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: _ctrl,
              decoration: const InputDecoration(
                labelText: 'Alasan Penolakan (Wajib)',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Tolak Transfer',
              variant: AppButtonVariant.danger,
              onPressed: () {
                if (_ctrl.text.trim().isEmpty) {
                  setState(() => _error = 'Alasan penolakan wajib diisi.');
                  return;
                }
                Navigator.of(context).pop(_ctrl.text.trim());
              },
            ),
          ],
        ),
      ),
    );
  }
}
