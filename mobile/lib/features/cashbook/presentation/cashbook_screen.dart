import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../pos/presentation/pos_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../trips/domain/trip_entities.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_cashbook_repository.dart';
import '../domain/cashbook_entities.dart';
import 'cashbook_providers.dart';

class CashbookScreen extends ConsumerWidget {
  const CashbookScreen({super.key});

  Future<void> _openAddExpense(
    BuildContext context,
    WidgetRef ref,
    TripEntity trip,
  ) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _AddExpenseSheet(tripId: trip.id),
    );
    if (added == true) {
      ref.invalidate(tripCashSummaryProvider);
      ref.invalidate(tripPosMetricsProvider);
      ref.invalidate(syncQueueProvider);
      ref.invalidate(handoverStatusProvider);
      ref.invalidate(currentTripReconciliationProvider);
      ref.invalidate(appSessionProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(currentTripProvider).value;
    final cashAsync = ref.watch(tripCashSummaryProvider);
    final shellState = ref.watch(appSessionProvider).value;
    final isPrimary = shellState?.isPrimaryWriter ?? true;
    final isBos = shellState?.isBos ?? false;

    final canAddExpense = trip != null &&
        isPrimary &&
        (trip.isActive || (isBos && trip.isPrep));

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text(
          'Buku Kas & Biaya Jalan',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: trip == null
          ? const EmptyStateView(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Belum Ada Perjalanan Aktif',
              description:
                  'Buku kas dan biaya jalan tercatat per perjalanan aktif.',
            )
          : cashAsync.when(
              loading: () => const AppLoadingView(),
              error: (err, _) => AppErrorView(
                message: 'Gagal memuat buku kas: $err',
                onRetry: () => ref.invalidate(tripCashSummaryProvider),
              ),
              data: (summary) {
                if (summary == null) return const SizedBox.shrink();

                return ResponsiveContent(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      ResponsiveGrid(
                        children: [
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                StatusPill(
                                  label: summary.tripCode,
                                  tone: StatusTone.primary,
                                  compact: true,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Kas Wajib Setor',
                                  style: AppTypography.metadata(context),
                                ),
                                const SizedBox(height: 4),
                                MoneyText(
                                  amount: summary.kasWajibSetor,
                                  style: AppTypography.numberLarge(
                                    context,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const Divider(height: 20),
                                _CashLine(
                                  label: 'Uang Jalan Awal',
                                  amount: summary.openingCash,
                                ),
                                const SizedBox(height: 6),
                                _CashLine(
                                  label: 'Tunai Nota Baru (T_baru)',
                                  amount: summary.cashNewInvoices,
                                  color: AppColors.success,
                                ),
                                const SizedBox(height: 6),
                                _CashLine(
                                  label: 'Tunai Piutang Lama (T_lama)',
                                  amount: summary.cashOldReceivables,
                                  color: AppColors.success,
                                ),
                                const SizedBox(height: 6),
                                _CashLine(
                                  label: 'Biaya Jalan (E)',
                                  amount: -summary.totalExpenses,
                                  color: AppColors.danger,
                                ),
                              ],
                            ),
                          ),
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Transaksi Non-Tunai (Di Luar Kas Fisik)',
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Transfer bank, potongan BS, dan pemakaian deposit tidak menambah atau mengurangi uang tunai mobil.',
                                  style: AppTypography.metadata(context),
                                ),
                                const Divider(height: 18),
                                _CashLine(
                                  label: 'Transfer Bank',
                                  amount: summary.pendingTransferTotal,
                                ),
                                const SizedBox(height: 6),
                                _CashLine(
                                  label: 'Potongan BS di Nota',
                                  amount: summary.bsDeductionTotal,
                                ),
                                const SizedBox(height: 6),
                                _CashLine(
                                  label: 'Pemakaian Deposit Toko',
                                  amount: summary.depositUsedTotal,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Riwayat Biaya Operasional (${summary.expenses.length})',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (summary.expenses.isEmpty)
                              Text(
                                'Belum ada pengeluaran jalan tercatat.',
                                style: AppTypography.metadata(context),
                              )
                            else
                              for (var i = 0; i < summary.expenses.length; i++) ...[
                                if (i > 0) const Divider(height: 16),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          StatusPill(
                                            label: summary.expenses[i].category,
                                            tone: StatusTone.warning,
                                            compact: true,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            summary.expenses[i].description,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    MoneyText(
                                      amount: summary.expenses[i].amount,
                                      color: AppColors.danger,
                                    ),
                                  ],
                                ),
                              ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
      bottomNavigationBar: trip == null
          ? null
          : ResponsiveContent(
              child: StickyBottomBar(
                primaryLabel: canAddExpense
                    ? 'Catat Biaya Jalan'
                    : !isPrimary
                        ? 'Mode Lihat (Terkunci)'
                        : 'Tersedia Saat Perjalanan Aktif',
                primaryIcon: canAddExpense ? Icons.add : Icons.lock_outline,
                onPressed:
                    canAddExpense ? () => _openAddExpense(context, ref, trip) : null,
              ),
            ),
    );
  }
}

class _CashLine extends StatelessWidget {
  const _CashLine({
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

class _AddExpenseSheet extends ConsumerStatefulWidget {
  const _AddExpenseSheet({required this.tripId});

  final int tripId;

  @override
  ConsumerState<_AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends ConsumerState<_AddExpenseSheet> {
  String _category = 'Bensin';
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  static const List<String> _categories = [
    'Bensin',
    'Tol',
    'Makan',
    'Parkir',
    'Lainnya',
  ];

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });

    final amount = int.tryParse(_amountCtrl.text.trim()) ?? 0;

    try {
      await ref.read(cashbookRepositoryProvider).addExpense(
            tripId: widget.tripId,
            category: _category,
            description: _descCtrl.text,
            amount: amount,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on CashbookValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan biaya jalan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
              'Catat Biaya Operasional Jalan',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final cat in _categories)
                  ChoiceChip(
                    label: Text(cat),
                    selected: _category == cat,
                    onSelected: (_) => setState(() => _category = cat),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nominal Biaya (Rp)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(
                labelText: 'Keterangan (Opsional)',
                hintText: 'Contoh: Isi BBM Pertalite Mobil 1',
              ),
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
              label: 'Simpan Biaya Jalan',
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
