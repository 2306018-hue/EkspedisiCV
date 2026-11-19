import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../cashbook/presentation/cashbook_providers.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/domain/stock_entities.dart';
import '../../stock/presentation/stock_providers.dart';
import '../../stores/presentation/store_providers.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_pos_repository.dart';
import '../domain/pos_entities.dart';
import 'pos_providers.dart';

class InvoiceRevisionSheet extends ConsumerStatefulWidget {
  const InvoiceRevisionSheet({super.key, required this.receipt});

  final InvoiceReceiptData receipt;

  static Future<bool> show(
    BuildContext context,
    InvoiceReceiptData receipt,
  ) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => InvoiceRevisionSheet(receipt: receipt),
    );
    return result ?? false;
  }

  @override
  ConsumerState<InvoiceRevisionSheet> createState() =>
      _InvoiceRevisionSheetState();
}

class _InvoiceRevisionSheetState extends ConsumerState<InvoiceRevisionSheet> {
  final _reasonCtrl = TextEditingController();
  late final List<TextEditingController> _balCtrls;
  late final List<TextEditingController> _pakCtrls;
  bool _submitting = false;
  String? _error;

  static const List<String> _reasonChips = [
    'Salah Jumlah Barang',
    'Kurang Muat',
    'Permintaan Toko',
    'Salah Input Harga/Item',
  ];

  @override
  void initState() {
    super.initState();
    _balCtrls = [
      for (final item in widget.receipt.items)
        TextEditingController(text: '${item.qtyBal}'),
    ];
    _pakCtrls = [
      for (final item in widget.receipt.items)
        TextEditingController(text: '${item.qtyPakRemainder}'),
    ];
    for (final c in [..._balCtrls, ..._pakCtrls]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    for (final c in [..._balCtrls, ..._pakCtrls]) {
      c.removeListener(_refresh);
      c.dispose();
    }
    super.dispose();
  }

  int _previewNewGross() {
    var total = 0;
    for (var i = 0; i < widget.receipt.items.length; i++) {
      final item = widget.receipt.items[i];
      final bal = int.tryParse(_balCtrls[i].text.trim()) ?? 0;
      final pak = int.tryParse(_pakCtrls[i].text.trim()) ?? 0;
      final qtyTotal = (bal * item.pakPerBal) + pak;
      total += qtyTotal * item.sellPricePak;
    }
    return total;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final updates = <InvoiceRevisionItemInput>[];
    for (var i = 0; i < widget.receipt.items.length; i++) {
      final item = widget.receipt.items[i];
      final bal = int.tryParse(_balCtrls[i].text.trim());
      final pak = int.tryParse(_pakCtrls[i].text.trim());
      if (bal == null || pak == null) {
        setState(() {
          _error = 'Kuantitas ${item.productName} harus berupa angka bulat.';
          _submitting = false;
        });
        return;
      }
      updates.add(
        InvoiceRevisionItemInput(
          invoiceItemId: item.invoiceItemId,
          productId: item.productId,
          productCode: item.productCode,
          productName: item.productName,
          pakPerBal: item.pakPerBal,
          sellPricePak: item.sellPricePak,
          originalQtyPak: item.qtyPakTotal,
          newQtyBal: bal,
          newQtyPakRemainder: pak,
        ),
      );
    }

    try {
      await ref.read(posRepositoryProvider).reviseInvoice(
            invoiceId: widget.receipt.invoiceId,
            reason: _reasonCtrl.text,
            updatedItems: updates,
          );
      ref.invalidate(invoiceReceiptProvider(widget.receipt.invoiceId));
      ref.invalidate(invoiceRevisionsProvider(widget.receipt.invoiceId));
      ref.invalidate(tripInvoicesProvider);
      ref.invalidate(allReceivablesProvider);
      ref.invalidate(fleetStockProvider);
      ref.invalidate(storesProvider);
      ref.invalidate(storeDetailProvider(widget.receipt.storeId));
      ref.invalidate(storeHistoryProvider(widget.receipt.storeId));
      ref.invalidate(tripCashSummaryProvider);
      ref.invalidate(tripPosMetricsProvider);
      ref.invalidate(currentTripProvider);
      ref.invalidate(bankTransfersProvider);
      ref.invalidate(tripBsGroupedProvider);
      ref.invalidate(syncQueueProvider);
      ref.invalidate(handoverStatusProvider);
      ref.invalidate(currentTripReconciliationProvider);
      ref.invalidate(appSessionProvider);

      if (mounted) Navigator.of(context).pop(true);
    } on PosValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal merevisi nota: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final newGross = _previewNewGross();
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
              'Revisi Nota • ${widget.receipt.invoiceNo}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Stok mobil asal dan jejak audit sebelum/sesudah akan otomatis diperbarui.',
              style: AppTypography.metadata(context),
            ),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < widget.receipt.items.length; i++) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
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
                      widget.receipt.items[i].productName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Awal: ${formatPakWithBal(widget.receipt.items[i].qtyPakTotal, widget.receipt.items[i].pakPerBal)} • ${formatRupiah(widget.receipt.items[i].sellPricePak)}/Pak',
                      style: AppTypography.metadata(context),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _balCtrls[i],
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText:
                                  'Bal (${widget.receipt.items[i].pakPerBal} Pak)',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: TextField(
                            controller: _pakCtrls[i],
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Sisa Pak',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            Text(
              'Alasan Revisi (Wajib)',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final chip in _reasonChips)
                  ChoiceChip(
                    label: Text(chip),
                    selected: _reasonCtrl.text.trim() == chip,
                    onSelected: (_) => setState(() => _reasonCtrl.text = chip),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: _reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Tulis alasan revisi',
                hintText: 'Contoh: Salah hitung 1 Bal di toko',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total Belanja Baru', style: AppTypography.metadata(context)),
                MoneyText(amount: newGross, color: AppColors.primary),
              ],
            ),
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
              label: 'Simpan Revisi Nota',
              icon: Icons.edit_note,
              isLoading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
