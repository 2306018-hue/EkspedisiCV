import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../cashbook/presentation/cashbook_providers.dart';
import '../../stores/domain/store_entities.dart';
import '../../stores/presentation/store_providers.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_pos_repository.dart';
import '../domain/pos_entities.dart';
import 'pos_providers.dart';

class PosReceivableSheet extends ConsumerStatefulWidget {
  const PosReceivableSheet({
    super.key,
    required this.tripId,
    required this.store,
    required this.entryMethod,
    this.manualCodeReason,
    required this.startedAt,
    this.initialInvoiceId,
  });

  final int tripId;
  final StoreConditionSummary store;
  final String entryMethod;
  final String? manualCodeReason;
  final String startedAt;
  final int? initialInvoiceId;

  static Future<bool> show(
    BuildContext context, {
    required int tripId,
    required StoreConditionSummary store,
    required String entryMethod,
    String? manualCodeReason,
    required String startedAt,
    int? initialInvoiceId,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => PosReceivableSheet(
        tripId: tripId,
        store: store,
        entryMethod: entryMethod,
        manualCodeReason: manualCodeReason,
        startedAt: startedAt,
        initialInvoiceId: initialInvoiceId,
      ),
    );
    return result ?? false;
  }

  @override
  ConsumerState<PosReceivableSheet> createState() => _PosReceivableSheetState();
}

class _PosReceivableSheetState extends ConsumerState<PosReceivableSheet> {
  int? _invoiceId;
  String _method = 'cash';
  final _amountCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _invoiceId = widget.initialInvoiceId;
    _amountCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(StoreInvoiceSummary invoice) async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    final amount = int.tryParse(_amountCtrl.text.trim()) ?? 0;

    try {
      await ref.read(posRepositoryProvider).submitOldReceivablePayment(
            tripId: widget.tripId,
            storeId: widget.store.storeId,
            invoiceId: invoice.id,
            entryMethod: widget.entryMethod,
            manualCodeReason: widget.manualCodeReason,
            startedAt: widget.startedAt,
            method: _method,
            cashReceived: amount,
          );
      ref.invalidate(storesProvider);
      ref.invalidate(storeDetailProvider(widget.store.storeId));
      ref.invalidate(storeHistoryProvider(widget.store.storeId));
      ref.invalidate(allReceivablesProvider);
      ref.invalidate(tripInvoicesProvider);
      ref.invalidate(tripCashSummaryProvider);
      ref.invalidate(tripPosMetricsProvider);
      ref.invalidate(currentTripProvider);
      if (mounted) Navigator.of(context).pop(true);
    } on PosValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal mencatat pembayaran piutang: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(storeHistoryProvider(widget.store.storeId));
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        bottomInset + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: historyAsync.when(
          loading: () => const AppLoadingView(message: 'Memuat daftar tagihan...'),
          error: (err, _) => AppErrorView(
            message: 'Gagal memuat tagihan: $err',
            onRetry: () =>
                ref.invalidate(storeHistoryProvider(widget.store.storeId)),
          ),
          data: (bundle) {
            final unpaid = bundle.receivables;
            if (unpaid.isEmpty) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const EmptyStateView(
                    icon: Icons.check_circle_outline,
                    title: 'Tidak Ada Piutang Toko',
                    description:
                        'Toko ini tidak memiliki tagihan yang belum lunas.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              );
            }

            final selected = unpaid.cast<StoreInvoiceSummary?>().firstWhere(
                  (i) => i?.id == _invoiceId,
                  orElse: () => unpaid.first,
                )!;
            final typedAmount = int.tryParse(_amountCtrl.text.trim()) ?? 0;
            final change = _method == 'cash' && typedAmount > selected.remainingDebt
                ? typedAmount - selected.remainingDebt
                : 0;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHeader(title: 'Bayar Piutang — ${widget.store.storeName}'),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<int>(
                  initialValue: selected.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Pilih Nota Tagihan'),
                  items: [
                    for (final inv in unpaid)
                      DropdownMenuItem(
                        value: inv.id,
                        child: Text(
                          '${inv.invoiceNo} (Sisa ${formatRupiah(inv.remainingDebt)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _invoiceId = v),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 'cash',
                        label: Text(
                          'Tunai',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: 'bank_transfer',
                        label: Text(
                          'Transfer Bank',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {_method},
                    onSelectionChanged: (s) =>
                        setState(() => _method = s.first),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal Dibayar (Rp)',
                    prefixText: 'Rp ',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: Text('Uang Pas (${formatRupiah(selected.remainingDebt)})'),
                      onPressed: () =>
                          _amountCtrl.text = '${selected.remainingDebt}',
                    ),
                    ActionChip(
                      label: const Text('Rp50.000'),
                      onPressed: () => _amountCtrl.text = '50000',
                    ),
                    ActionChip(
                      label: const Text('Rp100.000'),
                      onPressed: () => _amountCtrl.text = '100000',
                    ),
                  ],
                ),
                if (change > 0) ...[
                  const SizedBox(height: AppSpacing.xs),
                  StatusPill(
                    label: 'Kembalian: ${formatRupiah(change)}',
                    tone: StatusTone.success,
                  ),
                ],
                if (_method == 'bank_transfer') ...[
                  const SizedBox(height: AppSpacing.xs),
                  const StatusPill(
                    label: 'Status: Menunggu Validasi Bos (tidak masuk kas mobil)',
                    tone: StatusTone.warning,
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
                  label: 'Simpan Pembayaran Piutang',
                  isLoading: _submitting,
                  onPressed: () => _submit(selected),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
