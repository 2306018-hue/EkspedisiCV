import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../cashbook/presentation/cashbook_providers.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/presentation/stock_providers.dart';
import '../../stores/presentation/store_providers.dart';
import '../../trips/presentation/trip_providers.dart';
import 'pos_providers.dart';

class PosStep4Payment extends ConsumerStatefulWidget {
  const PosStep4Payment({
    super.key,
    required this.tripId,
    required this.onInvoiceCreated,
  });

  final int tripId;
  final ValueChanged<int> onInvoiceCreated;

  @override
  ConsumerState<PosStep4Payment> createState() => _PosStep4PaymentState();
}

class _PosStep4PaymentState extends ConsumerState<PosStep4Payment> {
  final _cashCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final wiz = ref.read(posWizardProvider);
      if (wiz.paymentMethod == 'cash' && wiz.cashReceived == 0) {
        ref.read(posWizardProvider.notifier).setCashReceived(wiz.netPayable);
        _cashCtrl.text = '${wiz.netPayable}';
      } else if (wiz.cashReceived > 0) {
        _cashCtrl.text = '${wiz.cashReceived}';
      }
    });
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate(String? current) async {
    final initial = DateTime.tryParse(current ?? '') ??
        DateTime.now().add(const Duration(days: 7));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      final iso =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      ref.read(posWizardProvider.notifier).setDueDate(iso);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final storeId = ref.read(posWizardProvider).store?.storeId;
    final result = await ref
        .read(posWizardProvider.notifier)
        .submitSale(widget.tripId);
    if (result?.invoiceId != null && mounted) {
      ref.invalidate(fleetStockProvider);
      ref.invalidate(storesProvider);
      if (storeId != null) {
        ref.invalidate(storeDetailProvider(storeId));
        ref.invalidate(storeHistoryProvider(storeId));
      }
      ref.invalidate(tripInvoicesProvider);
      ref.invalidate(allReceivablesProvider);
      ref.invalidate(tripBsGroupedProvider);
      ref.invalidate(tripCashSummaryProvider);
      ref.invalidate(tripPosMetricsProvider);
      ref.invalidate(currentTripProvider);
      ref.invalidate(bankTransfersProvider);
      ref.invalidate(syncQueueProvider);
      ref.invalidate(handoverStatusProvider);
      ref.invalidate(currentTripReconciliationProvider);
      ref.invalidate(appSessionProvider);
      widget.onInvoiceCreated(result!.invoiceId!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wiz = ref.watch(posWizardProvider);
    final store = wiz.store;
    if (store == null) return const SizedBox.shrink();

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ringkasan Tagihan',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _BillRow(label: 'Total Belanja', amount: wiz.grossTotal),
                    if (wiz.bsDeductedToInvoice > 0) ...[
                      const SizedBox(height: 6),
                      _BillRow(
                        label: 'Potongan Retur BS',
                        amount: -wiz.bsDeductedToInvoice,
                        color: AppColors.danger,
                      ),
                    ],
                    if (store.hasDeposit && wiz.afterBs > 0) ...[
                      const Divider(height: 18),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: wiz.useDeposit,
                        onChanged: (v) {
                          ref.read(posWizardProvider.notifier).setUseDeposit(v);
                          final updated = ref.read(posWizardProvider);
                          if (updated.paymentMethod == 'cash') {
                            ref
                                .read(posWizardProvider.notifier)
                                .setCashReceived(updated.netPayable);
                            _cashCtrl.text = '${updated.netPayable}';
                          }
                        },
                        title: const Text(
                          'Pakai Saldo Deposit Toko',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Saldo tersedia: ${formatRupiah(store.depositBalance)}',
                        ),
                      ),
                      if (wiz.depositUsed > 0)
                        _BillRow(
                          label: 'Pemakaian Deposit',
                          amount: -wiz.depositUsed,
                          color: AppColors.success,
                        ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.controlRadius,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Total Tagihan Bersih',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                            ),
                          ),
                          MoneyText(
                            amount: wiz.netPayable,
                            style: AppTypography.numberLarge(
                              context,
                              color: AppColors.primary,
                            ).copyWith(fontSize: 22),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (wiz.netPayable > 0) ...[
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Metode Pembayaran',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'cash',
                              label: Text('Tunai'),
                            ),
                            ButtonSegment(
                              value: 'bank_transfer',
                              label: Text('Transfer'),
                            ),
                            ButtonSegment(
                              value: 'credit',
                              label: Text('Piutang'),
                            ),
                          ],
                          selected: {wiz.paymentMethod},
                          onSelectionChanged: (s) {
                            ref
                                .read(posWizardProvider.notifier)
                                .setPaymentMethod(s.first);
                            final updated = ref.read(posWizardProvider);
                            _cashCtrl.text = s.first == 'cash'
                                ? '${updated.netPayable}'
                                : '0';
                          },
                        ),
                      ),
                      if (wiz.paymentMethod == 'cash') ...[
                        const SizedBox(height: AppSpacing.sm),
                        TextField(
                          controller: _cashCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (v) {
                            final parsed = int.tryParse(v.trim()) ?? 0;
                            ref
                                .read(posWizardProvider.notifier)
                                .setCashReceived(parsed);
                          },
                          decoration: const InputDecoration(
                            labelText: 'Uang Tunai Diterima (Rp)',
                            prefixText: 'Rp ',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ActionChip(
                              label: Text(
                                'Uang Pas (${formatRupiah(wiz.netPayable)})',
                              ),
                              onPressed: () {
                                _cashCtrl.text = '${wiz.netPayable}';
                                ref
                                    .read(posWizardProvider.notifier)
                                    .setCashReceived(wiz.netPayable);
                              },
                            ),
                            ActionChip(
                              label: const Text('Rp50.000'),
                              onPressed: () {
                                _cashCtrl.text = '50000';
                                ref
                                    .read(posWizardProvider.notifier)
                                    .setCashReceived(50000);
                              },
                            ),
                            ActionChip(
                              label: const Text('Rp100.000'),
                              onPressed: () {
                                _cashCtrl.text = '100000';
                                ref
                                    .read(posWizardProvider.notifier)
                                    .setCashReceived(100000);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (wiz.changeAmount > 0)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: AppColors.successBg,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.controlRadius,
                              ),
                              border: Border.all(
                                color: AppColors.success.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Uang Kembalian',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.success,
                                      ),
                                ),
                                MoneyText(
                                  amount: wiz.changeAmount,
                                  style: AppTypography.numberLarge(
                                    context,
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (wiz.remainingDebt > 0)
                          StatusPill(
                            label:
                                'Bayar Sebagian • Sisa Piutang: ${formatRupiah(wiz.remainingDebt)}',
                            tone: StatusTone.warning,
                          )
                        else if (wiz.cashReceived == wiz.netPayable)
                          const StatusPill(
                            label: 'Status: Lunas Tunai',
                            tone: StatusTone.success,
                          ),
                      ],
                      if (wiz.paymentMethod == 'bank_transfer') ...[
                        const SizedBox(height: AppSpacing.sm),
                        const StatusPill(
                          label:
                              'Status: Menunggu Validasi Bos (tidak menambah kas mobil)',
                          tone: StatusTone.warning,
                        ),
                      ],
                      if (wiz.needsDueDate) ...[
                        const Divider(height: 24),
                        Text(
                          'Tanggal Jatuh Tempo Piutang (Wajib)',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final days in [0, 7, 14, 30])
                              ChoiceChip(
                                label: Text(
                                  days == 0 ? 'Hari Ini' : '+$days Hari',
                                ),
                                selected: wiz.dueDate ==
                                    PosWizardNotifier.defaultDueDateIso(days),
                                onSelected: (_) => ref
                                    .read(posWizardProvider.notifier)
                                    .setDueDate(
                                      PosWizardNotifier.defaultDueDateIso(days),
                                    ),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        OutlinedButton.icon(
                          onPressed: () => _pickDueDate(wiz.dueDate),
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text(
                            'Jatuh Tempo: ${wiz.dueDate ?? "Pilih Tanggal"}',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ] else ...[
                const SizedBox(height: AppSpacing.md),
                const AppCard(
                  backgroundColor: AppColors.successBg,
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline, color: AppColors.success),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tagihan Rp0 — lunas tertutup potongan BS / Deposit Toko.',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (wiz.errorMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  wiz.errorMessage!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        StickyBottomBar(
          summaryLeft: wiz.remainingDebt > 0
              ? 'Sisa Piutang: ${formatRupiah(wiz.remainingDebt)}'
              : 'Total Nota',
          summaryRight: formatRupiah(wiz.netPayable),
          primaryLabel: 'Simpan & Terbitkan Nota',
          primaryIcon: Icons.receipt_long,
          isLoading: wiz.isSubmitting,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.label,
    required this.amount,
    this.color,
  });

  final String label;
  final int amount;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.metadata(context)),
        Text(
          amount < 0
              ? '-${formatRupiah(amount.abs())}'
              : formatRupiah(amount),
          style: AppTypography.numberMedium(context, color: color),
        ),
      ],
    );
  }
}
